// Steam Frame: tests for SmoothVideoQueue (src/video/smooth_video_queue.h).
// g++ -std=c++17 -O1 -I../src/video smooth_video_queue_test.cpp -o /tmp/svq && /tmp/svq
#include "smooth_video_queue.h"
#include <cassert>
#include <cstdio>

using Q = SmoothVideoQueue<std::vector<uint8_t>>;

// PC times start well above 0 (0 means "no PC time").
static const int64_t T0 = 5000000;

static void push(Q &q, int64_t pc, int64_t now, uint8_t mark) {
    pc = pc == 0 && now == 5000 ? 0 : pc + T0; // the "no PC time" case passes 0 at now 5000
    uint8_t y[4 * 2] = {mark, mark, mark, mark, mark, mark, mark, mark};
    uint8_t uv[4] = {mark, mark, mark, mark};
    q.push(4, 2, y, 4, uv, 4, pc, now);
}

int main() {
    const int64_t P = 8333;   // a 120 fps PC
    const int64_t D = 11111;  // one 90 Hz headset frame
    {
        // Pictures that arrive bunched are shown at the PC's spacing.
        Q q;
        Q::Frame out;
        const int64_t gap = 30000;  // PC clock to here
        push(q, 0, gap, 1);         // on time: sets the smallest gap
        push(q, P, gap + P + 9000, 2);      // late
        push(q, 2 * P, gap + 2 * P + 1000, 3); // nearly on time, right after
        // At the first's due time only picture 1 is due.
        assert(q.take(gap + D, D, out) && out.y[0] == 1);
        // Picture 2 is due at P + gap + D, picture 3 one PC frame later.
        assert(q.take(gap + P + D, D, out) && out.y[0] == 2);
        assert(!q.take(gap + P + D + 1000, D, out));
        assert(q.take(gap + 2 * P + D, D, out) && out.y[0] == 3);
        Q::Stats s = q.take_stats();
        assert(s.shown == 3 && s.skipped == 0 && s.overflowed == 0 && s.gap_us == gap - T0);
    }
    {
        // Two due at once: the newer is shown and the older counted as skipped.
        Q q;
        Q::Frame out;
        push(q, 0, 1000, 1);
        push(q, P, 1000 + P, 2);
        assert(q.take(1000 + P + D, D, out) && out.y[0] == 2);
        assert(q.take_stats().skipped == 1);
    }
    {
        // Too many waiting: the oldest go.
        Q q;
        for (int i = 0; i < 7; i++) push(q, i * P, 500 + i * P, uint8_t(i));
        assert(q.waiting() == Q::kMaxWaiting);
        assert(q.take_stats().overflowed == 3);
    }
    {
        // A wrong clock match can't hold a picture back past twice the delay.
        Q q;
        Q::Frame out;
        push(q, 0, 0, 1);                 // gap 0
        push(q, 1000000000, 1000, 2);     // the PC's clock jumped ahead
        assert(q.take(D, D, out) && out.y[0] == 1);
        assert(!q.take(D + 10, D, out));
        assert(q.take(1000 + 2 * D + 1, D, out) && out.y[0] == 2);
    }
    {
        // Without a PC time the picture is due one delay after it was ready.
        Q q;
        Q::Frame out;
        push(q, 0, 5000, 1);
        assert(!q.take(5000 + D - 1, D, out));
        assert(q.take(5000 + D, D, out) && out.y[0] == 1);
        q.clear();
        assert(q.waiting() == 0);
    }
    {
        // Rows are packed tightly from a pitched source.
        Q q;
        Q::Frame out;
        uint8_t y[2 * 8] = {1, 2, 9, 9, 9, 9, 9, 9, 3, 4, 9, 9, 9, 9, 9, 9};
        uint8_t uv[8] = {5, 6, 9, 9, 9, 9, 9, 9};
        q.push(2, 2, y, 8, uv, 8, T0, 0);
        assert(q.take(D, D, out));
        assert(out.y.size() == 4 && out.y[0] == 1 && out.y[1] == 2 && out.y[2] == 3 && out.y[3] == 4);
        assert(out.uv.size() == 2 && out.uv[0] == 5 && out.uv[1] == 6);
    }
    std::printf("smooth video queue: all tests passed\n");
    return 0;
}
