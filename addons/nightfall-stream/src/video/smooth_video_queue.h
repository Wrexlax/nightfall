#pragma once

// Steam Frame: Smooth Video (not offered in the menu, and off).
//
// Normally each decoded picture is put on the screen as soon as it is ready,
// and a newer one that comes before the next headset frame replaces it. When
// pictures arrive unevenly (two in one headset frame, none in the next; the
// network or the decoder bunching them), one is never seen and another is
// shown twice: dragging a window judders.
//
// With Smooth Video, pictures wait here and are shown by the time the PC gave
// them (its presentation time), a little later than the earliest they could
// be: the PC's clock is matched to the headset's by the smallest gap seen
// between "the PC says this picture is from T" and "it was ready here" over the
// last couple of seconds, and each picture is due that gap plus `delay` after
// its PC time. Pictures that come late in a bunch are then still shown one
// after the other, at the spacing the PC drew them. The cost is that delay
// (one headset frame) on every picture.
//
// It cannot even out a PC that draws unevenly, or the mismatch between the
// PC's rate and the headset's (120 on the PC against 90 in the headset).
//
// Templated on the byte buffer so that the queue can be tested without Godot
// (test/smooth_video_queue_test.cpp); the uploader uses PackedByteArray.

#include <algorithm>
#include <cstdint>
#include <cstring>
#include <deque>
#include <mutex>
#include <utility>
#include <vector>

template <typename Buffer>
struct SmoothVideoBuffers {
    static void resize(Buffer &b, size_t n) { b.resize(n); }
    static uint8_t *data(Buffer &b) { return b.data(); }
    static size_t size(const Buffer &b) { return b.size(); }
};

template <typename Buffer>
class SmoothVideoQueue {
public:
    struct Frame {
        Buffer y;
        Buffer uv;
        int width = 0;
        int height = 0;
        int64_t pc_us = 0;      // the PC's presentation time
        int64_t ready_us = 0;   // when it was ready here (steady clock)
    };

    struct Stats {
        int shown = 0;          // pictures put on the screen
        int skipped = 0;        // due at the same time as a newer one, not shown
        int overflowed = 0;     // dropped because too many were waiting
        int64_t held_us = 0;    // total time the shown ones waited here
        int64_t gap_us = 0;     // the matched gap between the clocks, now
    };

    static constexpr size_t kMaxWaiting = 4;
    static constexpr int64_t kWindowUs = 1000000;   // the smallest gap is kept over 1 to 2 s

    // Decoder thread: a picture is ready. Rows are copied tightly packed.
    void push(int width, int height, const uint8_t *y, int y_pitch, const uint8_t *uv, int uv_pitch,
              int64_t pc_us, int64_t now_us) {
        std::lock_guard<std::mutex> lock(mutex_);
        Frame f = _spare();
        const size_t ys = size_t(width) * size_t(height);
        const size_t uvs = size_t(width) * size_t(height / 2);
        if (SmoothVideoBuffers<Buffer>::size(f.y) != ys) SmoothVideoBuffers<Buffer>::resize(f.y, ys);
        if (SmoothVideoBuffers<Buffer>::size(f.uv) != uvs) SmoothVideoBuffers<Buffer>::resize(f.uv, uvs);
        uint8_t *dy = SmoothVideoBuffers<Buffer>::data(f.y);
        uint8_t *duv = SmoothVideoBuffers<Buffer>::data(f.uv);
        for (int r = 0; r < height; r++) std::memcpy(dy + size_t(r) * width, y + size_t(r) * y_pitch, width);
        for (int r = 0; r < height / 2; r++) std::memcpy(duv + size_t(r) * width, uv + size_t(r) * uv_pitch, width);
        f.width = width;
        f.height = height;
        // Without a PC time (0), the time it was ready stands in: no smoothing,
        // only the delay.
        f.pc_us = pc_us != 0 ? pc_us : now_us;
        f.ready_us = now_us;
        _note_gap(now_us - f.pc_us, now_us);
        // A picture older than the last one shown (the PC's clock jumped, or
        // pictures came out of order) is shown at once, so nothing gets stuck.
        waiting_.push_back(std::move(f));
        while (waiting_.size() > kMaxWaiting) {
            spare_.push_back(std::move(waiting_.front()));
            waiting_.pop_front();
            stats_.overflowed++;
        }
    }

    // Drawing thread, once a headset frame: the newest picture that is due by
    // now, into `out` (its old buffers are kept for reuse). False when none is
    // due yet (the picture on the screen stays).
    bool take(int64_t now_us, int64_t delay_us, Frame &out) {
        std::lock_guard<std::mutex> lock(mutex_);
        if (waiting_.empty()) return false;
        const int64_t gap = _gap();
        int due = -1;
        for (size_t i = 0; i < waiting_.size(); i++) {
            if (waiting_[i].pc_us + gap + delay_us <= now_us) due = int(i);
            else break;
        }
        // Nothing waits longer than the delay and a frame more than its earliest
        // (so a wrong clock match can't hold the picture back).
        if (due < 0 && now_us - waiting_.front().ready_us > delay_us * 2) due = 0;
        if (due < 0) return false;
        for (int i = 0; i < due; i++) {
            spare_.push_back(std::move(waiting_.front()));
            waiting_.pop_front();
            stats_.skipped++;
        }
        spare_.push_back(std::move(out));
        out = std::move(waiting_.front());
        waiting_.pop_front();
        stats_.shown++;
        stats_.held_us += now_us - out.ready_us;
        return true;
    }

    // Everything waiting is let go (Smooth Video turned off, a new stream).
    void clear() {
        std::lock_guard<std::mutex> lock(mutex_);
        while (!waiting_.empty()) {
            spare_.push_back(std::move(waiting_.front()));
            waiting_.pop_front();
        }
        have_gap_ = false;
    }

    size_t waiting() const {
        std::lock_guard<std::mutex> lock(mutex_);
        return waiting_.size();
    }

    // The counts since the last call.
    Stats take_stats() {
        std::lock_guard<std::mutex> lock(mutex_);
        Stats s = stats_;
        s.gap_us = have_gap_ ? _gap() : 0;
        stats_ = Stats();
        return s;
    }

private:
    Frame _spare() {
        if (spare_.empty()) return Frame();
        Frame f = std::move(spare_.back());
        spare_.pop_back();
        return f;
    }

    // The smallest gap over two windows of kWindowUs: this one and the last.
    void _note_gap(int64_t gap, int64_t now_us) {
        if (!have_gap_) {
            have_gap_ = true;
            this_min_ = last_min_ = gap;
            window_start_ = now_us;
            return;
        }
        if (now_us - window_start_ >= kWindowUs) {
            last_min_ = this_min_;
            this_min_ = gap;
            window_start_ = now_us;
        } else {
            this_min_ = std::min(this_min_, gap);
        }
    }

    int64_t _gap() const { return std::min(this_min_, last_min_); }

    mutable std::mutex mutex_;
    std::deque<Frame> waiting_;
    std::vector<Frame> spare_;
    Stats stats_;
    bool have_gap_ = false;
    int64_t this_min_ = 0;
    int64_t last_min_ = 0;
    int64_t window_start_ = 0;
};
