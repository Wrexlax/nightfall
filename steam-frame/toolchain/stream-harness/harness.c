// Feeds HEVC-shaped Sunshine video packets through moonlight-common-c's real
// RtpVideoQueue.c and VideoDepacketizer.c, with a model host that answers an
// IDR request two frames later. Scenarios cover a frame completed by late
// packets, real packet loss, and a whole frame lost.
#include "Limelight-internal.h"
#include <stdarg.h>

// ---- globals the two files use ----
static uint64_t nowUs = 1000000;
static int idrRequests, rfiRequests, submitted, rfiOn;
static int hostIdrAt = -1, hostRfiAt = -1, curSendFrame;
static int dupAll;
static int quiet;
static int lastSubmitted;
uint64_t PltGetMicroseconds(void) { return nowUs; }
uint64_t PltGetMillis(void) { return nowUs / 1000; }
void LiRequestIdrFrame(void) { idrRequests++; if (hostIdrAt < 0) hostIdrAt = curSendFrame + 2; if (!quiet) printf("   >> IDR requested while sending frame %d\n", curSendFrame); }
void connectionDetectedFrameLoss(uint32_t s, uint32_t e) { rfiRequests++; if (hostRfiAt < 0) hostRfiAt = curSendFrame + 2; if (!quiet) printf("   >> RFI %u-%u\n", s, e); }
void connectionReceivedCompleteFrame(uint32_t f, bool ltr) {}
void connectionSawFrame(uint32_t f) {}
void connectionSendFrameFecStatus(PSS_FRAME_FEC_STATUS s) {}
bool isReferenceFrameInvalidationEnabled(void) { return rfiOn; }
void notifyKeyFrameReceived(void) {}
static void logcb(const char* fmt, ...) { if (quiet) return; va_list ap; va_start(ap, fmt); printf("   lib: "); vprintf(fmt, ap); va_end(ap); size_t n = strlen(fmt); if (!n || fmt[n-1] != '\n') printf("\n"); }
static int submitDU(PDECODE_UNIT du) { submitted++; lastSubmitted = du->frameNumber; return DR_OK; }

int AppVersionQuad[4] = {7, 1, 431, -1};
STREAM_CONFIGURATION StreamConfig;
CONNECTION_LISTENER_CALLBACKS ListenerCallbacks;
DECODER_RENDERER_CALLBACKS VideoCallbacks;
int NegotiatedVideoFormat = VIDEO_FORMAT_H265;

// ---- packets ----
#define PAYLOAD 1024
#define NDATA 10
#define FECPCT 20
#define NPARITY ((NDATA * FECPCT + 99) / 100)
static RTP_VIDEO_QUEUE q;
static uint16_t seqBase;
static uint32_t streamIdx;

static void sendPacket(int frame, int idx, bool idr);
static int frameTypeFor;
static void sendPacket1(int frame, int idx, bool idr) {
    int len = 16 + 16 + PAYLOAD;
    char* buf = calloc(1, len + sizeof(RTPV_QUEUE_ENTRY));
    PRTP_PACKET rtp = (PRTP_PACKET)buf;
    rtp->header = 0x80 | FLAG_EXTENSION;
    rtp->packetType = 96;
    rtp->sequenceNumber = (uint16_t)(seqBase + (frame - 1) * (NDATA + NPARITY) + idx);
    rtp->timestamp = (uint32_t)(frame * 1250);
    PNV_VIDEO_PACKET nv = (PNV_VIDEO_PACKET)(buf + 16);
    nv->streamPacketIndex = ((uint32_t)((frame - 1) * NDATA + idx)) << 8;
    nv->frameIndex = frame;
    nv->flags = FLAG_CONTAINS_PIC_DATA | (idx == 0 ? FLAG_SOF : 0) | (idx == NDATA - 1 ? FLAG_EOF : 0);
    nv->multiFecFlags = 0x10; nv->multiFecBlocks = 0;
    nv->fecInfo = (NDATA << 22) | (idx << 12) | (FECPCT << 4);
    unsigned char* p = (unsigned char*)(buf + 32);
    memset(p, 0xAA, PAYLOAD);
    if (idx == 0) {
        unsigned char hdr[8] = {0x01, 0, 0, idr ? 2 : frameTypeFor, 0, 0, 0, 0};
        memcpy(p, hdr, 8);
        static const unsigned char idrNals[] = {0,0,0,1,0x40,0x01,0xAA,0xAA, 0,0,0,1,0x42,0x01,0xAA,0xAA, 0,0,0,1,0x44,0x01,0xAA,0xAA, 0,0,0,1,0x26,0x01};
        static const unsigned char pNals[] = {0,0,0,1,0x02,0x01};
        if (idr) memcpy(p + 8, idrNals, sizeof(idrNals)); else memcpy(p + 8, pNals, sizeof(pNals));
    }
    int r = RtpvAddPacket(&q, rtp, len, (PRTPV_QUEUE_ENTRY)(buf + len)); if (!quiet && getenv("HDBG")) printf("   pkt f%d i%d -> %d (cur %u)\n", frame, idx, r, q.currentFrameNumber); if (r != RTPF_RET_QUEUED) free(buf);
}

static void sendPacket(int frame, int idx, bool idr) { sendPacket1(frame, idx, idr); if (dupAll) sendPacket1(frame, idx, idr); }
typedef enum { NORMAL, LATE3, LOST3, WHOLE, TOOLATE } KIND;
// Sends frames 1..total; frame 'special' is handled by 'kind'.
static void scenario(const char* name, KIND kind, int special, int total, int rfi) {
    memset(&q, 0, sizeof(q));
    rfiOn = rfi; hostRfiAt = -1; idrRequests = rfiRequests = submitted = 0; lastSubmitted = 0; hostIdrAt = -1;
    seqBase = 100; nowUs = 1000000;
    RtpvInitializeQueue(&q);
    initializeVideoDepacketizer(PAYLOAD);
    printf("== %s (RFI %s)\n", name, rfi ? "on" : "off");
    int longestGap = 0, gapStart = 0, prevSubmitted = 0, lastGoodFrame = 0;
    for (int f = 1; f <= total; f++) {
        curSendFrame = f;
        bool idr = (f == 1) || (hostIdrAt >= 0 && f >= hostIdrAt);
        if (idr && f != 1) { hostIdrAt = -1; if (!quiet) printf("   host sends IDR as frame %d\n", f); }
        frameTypeFor = 1;
        if (!idr && hostRfiAt >= 0 && f >= hostRfiAt) { hostRfiAt = -1; frameTypeFor = 5; if (!quiet) printf("   host sends a post-invalidation P-frame as frame %d\n", f); }
        nowUs += 13889; // 72 Hz
        if (f == special && kind == WHOLE) continue;
        if (f == special && kind != NORMAL) {
            if (kind == TOOLATE) { for (int i = 0; i < NDATA; i++) if (i < 3 || i > 5) sendPacket(f, i, idr); goto counted; }
            for (int i = 0; i < NDATA; i++) if (i < 3 || i > 5) sendPacket(f, i, idr);
            if (kind == LATE3) { nowUs += 4000; for (int i = 3; i <= 5; i++) sendPacket(f, i, idr); }
        } else {
            for (int i = 0; i < NDATA; i++) sendPacket(f, i, idr);
            if (kind == TOOLATE && f == special + 1) { for (int i = 3; i <= 5; i++) sendPacket(special, i, false); }
        }
        counted:
        if (submitted > prevSubmitted) { lastGoodFrame = f; prevSubmitted = submitted; }
        else { int gap = f - lastGoodFrame; if (gap > longestGap) longestGap = gap; }
    }
    // the last frame is held until the next one starts; push it with one more
    printf("   RESULT: %d of %d frames shown, longest run without a new picture %d frames (%.0f ms), IDR requests %d, RFI requests %d\n",
           submitted, total, longestGap, longestGap * 13.889, idrRequests, rfiRequests);
}

int main(int argc, char** argv) {
    quiet = argc > 1 && argv[1][0];
    ListenerCallbacks.logMessage = logcb;
    VideoCallbacks.capabilities = CAPABILITY_DIRECT_SUBMIT;
    VideoCallbacks.submitDecodeUnit = submitDU;
    StreamConfig.packetSize = PAYLOAD;
    if (argc > 2) { scenario("D no loss", NORMAL, 0, 6, 0); return 0; }
    scenario("A frame completed by late packets", LATE3, 11, 200, 0);
    scenario("B three packets really lost", LOST3, 11, 200, 0);
    scenario("C whole frame lost", WHOLE, 11, 200, 0);
    scenario("D no loss", NORMAL, 0, 200, 0);
    scenario("E late packets, RFI on", LATE3, 11, 200, 1);
    scenario("F three packets lost, RFI on", LOST3, 11, 200, 1);
    scenario("G late packets arrive after the next frame began", TOOLATE, 11, 200, 0);
    dupAll = 1;
    scenario("H every packet twice (two links), frame completed late", LATE3, 11, 200, 0);
    scenario("I every packet twice (two links), three really lost", LOST3, 11, 200, 0);
    dupAll = 0;
    return 0;
}
