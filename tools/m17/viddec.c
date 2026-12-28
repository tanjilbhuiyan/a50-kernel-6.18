// M17.3: decode a video file through Android's codec service and print a hash per picture, without the screen.
// usage: viddec FILE CODEC surface|buffer [HASHFILE] [seek | dump=N]  (dump: write the luma of picture N, by time order, to HASHFILE.N)
//     (codec e.g. OMX.Exynos.avc.dec or c2.android.avc.decoder)
// surface: pictures go to an image queue, the way a player shows them; buffer: the codec copies them out.
#include <fcntl.h>
#include <media/NdkImageReader.h>
#include <media/NdkMediaCodec.h>
#include <media/NdkMediaExtractor.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
static FILE *out;
static int pictures, backwards, unread;
static int64_t last_pts = -1;
static int dump = -1; static const char *dump_name; static int64_t dump_pts;

static uint64_t fnv(uint64_t h, const uint8_t *p, int n, int step) {
    for (int i = 0; i < n; i++) h = (h ^ p[i * step]) * 1099511628211ull;
    return h;
}
// Every 8th line is enough to notice a wrong or unfinished picture and keeps the test short
static void picture(int64_t pts, const uint8_t *y, int ys, const uint8_t *u, const uint8_t *v, int cs, int step, int w, int h) {
    uint64_t a = 14695981039346656037ull;
    for (int r = 0; r < h; r += 8) a = fnv(a, y + (size_t)r * ys, w, 1);
    for (int r = 0; r < h / 2; r += 8) { a = fnv(a, u + (size_t)r * cs, w / 2, step); a = fnv(a, v + (size_t)r * cs, w / 2, step); }
    if (dump >= 0 && llabs(pts - dump_pts) < 5000) {
        char n[300]; snprintf(n, sizeof(n), "%s.%d", dump_name, dump); FILE *d = fopen(n, "w");
        if (d) { for (int r = 0; r < h; r++) fwrite(y + (size_t)r * ys, 1, w, d); fclose(d); }
    }
    if (pts <= last_pts) backwards++;
    last_pts = pts;
    if (out) fprintf(out, "%d %lld %016llx\n", pictures, (long long)pts, (unsigned long long)a);
    pictures++;
}
static void take_images(AImageReader *rd, int wait) {
    AImage *im;
    for (int t = 0; t <= wait; t++) {
        while (AImageReader_acquireNextImage(rd, &im) == AMEDIA_OK) {
            uint8_t *p[3]; int n, s[3], step; int64_t ts; AImageCropRect c; int ok = 1;
            for (int i = 0; i < 3; i++) if (AImage_getPlaneData(im, i, &p[i], &n) || AImage_getPlaneRowStride(im, i, &s[i])) ok = 0;
            AImage_getTimestamp(im, &ts); AImage_getCropRect(im, &c);
            if (ok) { AImage_getPlanePixelStride(im, 1, &step); picture(ts / 1000, p[0], s[0], p[1], p[2], s[1], step, c.right - c.left, c.bottom - c.top); }
            else { unread++; pictures++; }
            AImage_delete(im);
            return;
        }
        if (t < wait) usleep(2000);
    }
}

int main(int argc, char **argv) {
    if (argc < 4) return 2;
    int surface = !strcmp(argv[3], "surface"), seek = argc > 5 && !strcmp(argv[5], "seek");
    if (argc > 5 && !strncmp(argv[5], "dump=", 5)) { dump = atoi(argv[5] + 5); dump_name = argv[4]; dump_pts = dump * 100000LL / 3; }
    out = argc > 4 && strcmp(argv[4], "-") ? fopen(argv[4], "w") : NULL;
    int fd = open(argv[1], O_RDONLY); off_t size = lseek(fd, 0, SEEK_END);
    AMediaExtractor *ex = AMediaExtractor_new(); AMediaFormat *f = NULL; const char *mime = NULL;
    if (AMediaExtractor_setDataSourceFd(ex, fd, 0, size)) { puts("FAIL cannot read the file"); return 1; }
    for (size_t i = 0; i < AMediaExtractor_getTrackCount(ex); i++) {
        f = AMediaExtractor_getTrackFormat(ex, i);
        if (AMediaFormat_getString(f, AMEDIAFORMAT_KEY_MIME, &mime) && !strncmp(mime, "video/", 6)) { AMediaExtractor_selectTrack(ex, i); break; }
    }
    int w = 0, h = 0; AMediaFormat_getInt32(f, AMEDIAFORMAT_KEY_WIDTH, &w); AMediaFormat_getInt32(f, AMEDIAFORMAT_KEY_HEIGHT, &h);
    AMediaCodec *c = AMediaCodec_createCodecByName(argv[2]); AImageReader *rd = NULL; ANativeWindow *win = NULL;
    if (!c) { puts("FAIL no such codec"); return 1; }
    if (surface) {
        if (AImageReader_newWithUsage(w, h, AIMAGE_FORMAT_YUV_420_888, AHARDWAREBUFFER_USAGE_CPU_READ_OFTEN, 3, &rd)) { puts("FAIL image queue"); return 1; }
        AImageReader_getWindow(rd, &win);
    } else AMediaFormat_setInt32(f, AMEDIAFORMAT_KEY_COLOR_FORMAT, 21);
    int rc = AMediaCodec_configure(c, f, win, NULL, 0);
    if (!rc) rc = AMediaCodec_start(c);
    if (rc) { printf("FAIL start %d\n", rc); return 1; }
    int in_end = 0, end = 0, fed = 0, stride = w, slice = h, color = 0, err = 0, seeked = 0, released = 0;
    double t0 = now(), last = t0, first = 0;
    while (!end && now() - last < 4 && now() - t0 < 40) {
        if (seek && !seeked && released == 30) {               // jump back to the start, as when dragging the position
            AMediaCodec_flush(c); AMediaExtractor_seekTo(ex, 0, AMEDIAEXTRACTOR_SEEK_CLOSEST_SYNC); in_end = 0; seeked = 1; last_pts = -1; last = now();
        }
        ssize_t i = 0;
        if (!in_end && (i = AMediaCodec_dequeueInputBuffer(c, 2000)) >= 0) {
            size_t cap; uint8_t *b = AMediaCodec_getInputBuffer(c, i, &cap);
            ssize_t n = AMediaExtractor_readSampleData(ex, b, cap);
            if (n < 0) { in_end = 1; AMediaCodec_queueInputBuffer(c, i, 0, 0, 0, AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM); }
            else { AMediaCodec_queueInputBuffer(c, i, 0, n, AMediaExtractor_getSampleTime(ex), 0); AMediaExtractor_advance(ex); fed++; }
        } else if (i < -1) { err = i; break; }
        AMediaCodecBufferInfo bi; ssize_t o = AMediaCodec_dequeueOutputBuffer(c, &bi, 2000);
        if (o == AMEDIACODEC_INFO_OUTPUT_FORMAT_CHANGED) {
            AMediaFormat *g = AMediaCodec_getOutputFormat(c);
            AMediaFormat_getInt32(g, "stride", &stride); AMediaFormat_getInt32(g, "slice-height", &slice); AMediaFormat_getInt32(g, "color-format", &color);
            printf("format %s\n", AMediaFormat_toString(g)); AMediaFormat_delete(g); last = now();
        } else if (o >= 0) {
            last = now(); if (!first) first = last;
            if (bi.flags & AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM) end = 1;
            if (!surface && bi.size > 0) {
                size_t cap; uint8_t *b = AMediaCodec_getOutputBuffer(c, o, &cap), *uv = b + (size_t)stride * slice;
                if (color == 19) picture(bi.presentationTimeUs, b, stride, uv, uv + stride / 2 * (slice / 2), stride / 2, 1, w, h);
                else picture(bi.presentationTimeUs, b, stride, uv, uv + 1, stride, 2, w, h);
            }
            AMediaCodec_releaseOutputBuffer(c, o, surface && bi.size > 0); released += bi.size > 0;
            if (surface && bi.size > 0) take_images(rd, 100);
        } else if (o < -3) { err = o; break; }
    }
    double t = now() - t0;
    if (surface) for (int k = 0; k < 5 && pictures < released; k++) take_images(rd, 50);
    AMediaCodec_stop(c); AMediaCodec_delete(c); if (rd) AImageReader_delete(rd); if (out) fclose(out);
    int ok = end && !err && !unread && !backwards && pictures == (seeked ? released : fed) && (!seek || seeked);
    printf("%s %s %s: %dx%d, %d packets in, %d pictures out, %d unread, %d out of order, end %d, error %d, first after %.2f s, %.1f pictures/s\n",
           ok ? "PASS" : "FAIL", argv[2], argv[3], w, h, fed, pictures, unread, backwards, end, err, first ? first - t0 : -1, pictures / t);
    return !ok;
}
