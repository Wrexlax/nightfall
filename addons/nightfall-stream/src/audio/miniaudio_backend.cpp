#include <algorithm>
#include <cstring>
#include <cstdio>
#include <chrono>
#include <thread>
#include <string>
#include "miniaudio_backend.h"

#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wall"
#pragma GCC diagnostic ignored "-Wextra"
#define MINIAUDIO_IMPLEMENTATION
#include <miniaudio.h>
#pragma GCC diagnostic pop

#include "nf_log.h"

namespace nightfall {

MiniaudioBackend::MiniaudioBackend() {}

MiniaudioBackend::~MiniaudioBackend() {
    shutdown();
}

void MiniaudioBackend::_ma_data_callback(ma_device *pDevice, void *pOutput, const void * /*pInput*/, uint32_t frameCount) {
    auto *self = static_cast<MiniaudioBackend *>(pDevice->pUserData);
    if (!self || !self->ring_ || self->paused_.load(std::memory_order_relaxed)) {
        memset(pOutput, 0, frameCount * 2 * sizeof(float));
        return;
    }

    // Play what is buffered and keep about target_ms_ queued. Steam Frame
    // port: when more than that is queued, catch up by reading ~2% more
    // than this callback plays and squeezing it in (inaudible), instead of
    // cutting the extra out (a click each time). Only a backlog far beyond
    // the target is still cut. A shortfall fades out and the next audio
    // fades back in, instead of jumping to silence and back.
    const int ch = self->channels_ > 0 ? self->channels_ : 2;
    float *out = static_cast<float *>(pOutput);
    const size_t total_samples = (size_t)frameCount * ch;
    const int target_ms = self->target_ms_.load(std::memory_order_relaxed);
    const size_t max_buffered = (size_t)self->sample_rate_ * ch * (size_t)target_ms / 1000;
    const size_t far_behind = (size_t)self->sample_rate_ * ch * (size_t)(target_ms + 150) / 1000;

    size_t avail = self->ring_->read_available();
    if (avail > far_behind + total_samples) {
        self->ring_->discard(avail - max_buffered - total_samples);
        self->trims_.fetch_add(1, std::memory_order_relaxed);
        avail = self->ring_->read_available();
    }

    const size_t in_frames = catchup_frames(frameCount);
    size_t read = 0;
    if (avail > max_buffered + total_samples && frameCount >= 2 &&
        in_frames * (size_t)ch <= self->catchup_buf_.size() && avail >= in_frames * (size_t)ch) {
        const size_t got = self->ring_->read(self->catchup_buf_.data(), in_frames * (size_t)ch);
        resample_linear(self->catchup_buf_.data(), got / (size_t)ch, out, frameCount, ch);
        read = total_samples;
        self->catchups_.fetch_add(1, std::memory_order_relaxed);
    } else {
        read = self->ring_->read(out, total_samples);
    }

    const size_t fade = 48;  // 1 ms at 48 kHz
    if (self->fade_in_next_ && read > 0) {
        const size_t n = std::min(fade, read / (size_t)ch);
        for (size_t f = 0; f < n; ++f)
            for (int c = 0; c < ch; ++c) out[f * ch + c] *= (float)(f + 1) / (float)(n + 1);
        self->fade_in_next_ = false;
    }
    if (read < total_samples) {
        const size_t have = read / (size_t)ch;
        const size_t n = std::min(fade, have);
        for (size_t f = 0; f < n; ++f)
            for (int c = 0; c < ch; ++c) out[(have - n + f) * ch + c] *= (float)(n - f) / (float)(n + 1);
        memset(out + read, 0, (total_samples - read) * sizeof(float));
        if (read > 0) self->underruns_.fetch_add(1, std::memory_order_relaxed);
        self->fade_in_next_ = true;
    }
}

size_t catchup_frames(size_t out_frames) {
    return out_frames + out_frames / 48 + 1;
}

void resample_linear(const float *in, size_t in_frames, float *out, size_t out_frames, int ch) {
    if (in_frames < 2 || out_frames < 2) {
        for (size_t f = 0; f < out_frames; ++f)
            for (int c = 0; c < ch; ++c) out[f * ch + c] = in_frames ? in[c] : 0.0f;
        return;
    }
    const double step = (double)(in_frames - 1) / (double)(out_frames - 1);
    for (size_t f = 0; f < out_frames; ++f) {
        const double pos = step * (double)f;
        size_t i = (size_t)pos;
        if (i >= in_frames - 1) i = in_frames - 2;
        const float t = (float)(pos - (double)i);
        for (int c = 0; c < ch; ++c)
            out[f * ch + c] = in[i * ch + c] + (in[(i + 1) * ch + c] - in[i * ch + c]) * t;
    }
}

bool MiniaudioBackend::initialize(int sample_rate, int channels, int buffer_frames) {
    if (initialized_.load()) return true;

    sample_rate_ = sample_rate;
    channels_ = channels;

    size_t ring_size = (size_t)(sample_rate * channels * 0.2);
    size_t pow2 = 1;
    while (pow2 < ring_size) pow2 <<= 1;
    ring_ = new SpscRingBuffer<float>(pow2);
    catchup_buf_.assign((size_t)(buffer_frames > 0 ? buffer_frames : 1024) * 2 * (size_t)channels + 64 * (size_t)channels, 0.0f);

    device_ = new ma_device();
    ma_device_config config = ma_device_config_init(ma_device_type_playback);
    config.playback.format = ma_format_f32;
    config.playback.channels = (ma_uint32)channels;
    config.sampleRate = (ma_uint32)sample_rate;
    config.periodSizeInFrames = (ma_uint32)buffer_frames;
    config.dataCallback = _ma_data_callback;
    config.pUserData = this;
    // A plain stream name. With "virtual" and "sink" in it SteamOS would leave
    // the stream out of Valve's spatializer (Moonlight XR's trick; see the
    // node.name patch in miniaudio.h), but the headset's volume buttons could
    // then run away after an install. SteamOS treats Nightfall like any other
    // app.
    config.pulse.pStreamNamePlayback = "Nightfall";

    ma_result result = ma_device_init(nullptr, &config, device_);
    if (result != MA_SUCCESS) {
        NF_LOG("MiniaudioBackend", "Init failed: %d", result);
        delete device_;
        device_ = nullptr;
        delete ring_;
        ring_ = nullptr;
        return false;
    }

    result = ma_device_start(device_);
    if (result != MA_SUCCESS) {
        NF_LOG("MiniaudioBackend", "Start failed: %d", result);
        ma_device_uninit(device_);
        delete device_;
        device_ = nullptr;
        delete ring_;
        ring_ = nullptr;
        return false;
    }

    initialized_.store(true);
    NF_LOG("MiniaudioBackend", "Initialized: %dHz %dch, period=%d, backend=%s",
           sample_rate, channels, buffer_frames, ma_get_backend_name(device_->pContext->backend));
    return true;
}

void MiniaudioBackend::shutdown() {
    if (!initialized_.load()) return;

    initialized_.store(false);

    if (device_) {
        ma_device_stop(device_);
        ma_device_uninit(device_);
        delete device_;
        device_ = nullptr;
    }

    if (ring_) {
        delete ring_;
        ring_ = nullptr;
    }
}

bool MiniaudioBackend::write_pcm(const float *data, size_t frames) {
    if (!ring_ || !initialized_.load()) return false;

    const int64_t now_us = std::chrono::duration_cast<std::chrono::microseconds>(
        std::chrono::steady_clock::now().time_since_epoch()).count();
    if (last_write_us_ != 0) {
        const int gap_ms = (int)((now_us - last_write_us_) / 1000);
        int target = target_ms_.load(std::memory_order_relaxed);
        // 20-300 ms gaps are network bursts; longer ones are the host going
        // quiet (e.g. a paused video) and say nothing about jitter.
        if (gap_ms >= 20 && gap_ms <= 300 && gap_ms + 25 > target) {
            target = gap_ms + 25 > 200 ? 200 : gap_ms + 25;
            target_ms_.store(target, std::memory_order_relaxed);
            last_decay_us_ = now_us;
        } else if (target > 40 && now_us - last_decay_us_ > 1000000) {
            // Ease back 5 ms a second once things are calm.
            target_ms_.store(target - 5 < 40 ? 40 : target - 5, std::memory_order_relaxed);
            last_decay_us_ = now_us;
        }
    }
    last_write_us_ = now_us;

    size_t samples = frames * (size_t)channels_;
    size_t written = ring_->write(data, samples);
    if (written != samples) overflows_.fetch_add(1, std::memory_order_relaxed);
    return written == samples;
}

void MiniaudioBackend::pause() {
    paused_.store(true);
    if (device_) ma_device_stop(device_);
}

void MiniaudioBackend::resume() {
    paused_.store(false);
    if (device_) ma_device_start(device_);
}

int MiniaudioBackend::get_latency_ms() const {
    if (!ring_ || !initialized_.load()) return 0;
    size_t avail = ring_->read_available();
    int frames = (int)(avail / (size_t)channels_);
    if (sample_rate_ > 0) {
        return frames * 1000 / sample_rate_;
    }
    return 0;
}

std::string MiniaudioBackend::get_debug_stats() const {
    char buf[160];
    snprintf(buf, sizeof(buf), "target=%dms underruns=%llu trims=%llu overflows=%llu catchups=%llu", target_ms_.load(),
             (unsigned long long)underruns_.load(), (unsigned long long)trims_.load(),
             (unsigned long long)overflows_.load(), (unsigned long long)catchups_.load());
    return buf;
}

std::string MiniaudioBackend::get_backend_name() const {
    if (device_ && device_->pContext) {
        return ma_get_backend_name(device_->pContext->backend);
    }
    return "miniaudio";
}

} // namespace nightfall
