#!/usr/bin/env python3
"""M17.1: decode a film with a chosen FFmpeg decoder through the phone's own libavcodec 62 (FFmpeg 8), no display.
ffmpeg_decode_test.py FILE DECODER [md5]     DECODER e.g. h264 (software) or h264_v4l2m2m (codec chip)
Prints frames, time, processor time; with md5 also a checksum over the visible picture as NV12."""
import ctypes as c
import hashlib
import resource
import sys
import time

F, A, U = c.CDLL("libavformat.so.62"), c.CDLL("libavcodec.so.62"), c.CDLL("libavutil.so.60")
P = c.c_void_p
for lib, names in ((A, ("avcodec_find_decoder_by_name", "avcodec_alloc_context3", "av_packet_alloc")), (U, ("av_frame_alloc",))):
    for n in names:
        getattr(lib, n).restype = P
i32 = lambda p, off: c.cast(p + off, c.POINTER(c.c_int))[0]
ptr = lambda p, off: c.cast(p + off, c.POINTER(P))[0]
AGAIN = -11
fmt = P()
assert F.avformat_open_input(c.byref(fmt), sys.argv[1].encode(), None, None) == 0
assert F.avformat_find_stream_info(fmt, None) >= 0
idx = F.av_find_best_stream(fmt, 0, -1, -1, None, 0)
stream = c.cast(ptr(fmt.value, 48), c.POINTER(P))[idx]
par = P(ptr(stream, 16))
dec = P(A.avcodec_find_decoder_by_name(sys.argv[2].encode()))
assert dec.value, "no such decoder"
ctx = P(A.avcodec_alloc_context3(dec))
assert A.avcodec_parameters_to_context(ctx, par) >= 0
r0, t0 = resource.getrusage(resource.RUSAGE_SELF), time.monotonic()
rc = A.avcodec_open2(ctx, dec, None)
assert rc == 0, f"open {rc}"
pkt, fr = P(A.av_packet_alloc()), P(U.av_frame_alloc())
md5 = hashlib.md5() if len(sys.argv) > 3 else None
n, info = 0, None


def drain():
    global n, info
    while True:
        rc = A.avcodec_receive_frame(ctx, fr)
        if rc < 0:
            return rc
        f, n = fr.value, n + 1
        w, h, pf = i32(f, 104), i32(f, 108), i32(f, 116)
        info = (w, h, pf)
        if md5:
            y, s = ptr(f, 0), i32(f, 64)
            for r in range(h):
                md5.update(c.string_at(y + r * s, w))
            if pf in (23, 24):                              # NV12, NV21 (V before U)
                uv, s = ptr(f, 8), i32(f, 68)
                for r in range(h // 2):
                    b = c.string_at(uv + r * s, w)
                    if pf == 24:
                        q = bytearray(w)
                        q[0::2], q[1::2] = b[1::2], b[0::2]
                        b = q
                    md5.update(b)
            else:                                           # YUV420P
                u, v, s = ptr(f, 8), ptr(f, 16), i32(f, 68)
                for r in range(h // 2):
                    b = bytearray(w)
                    b[0::2], b[1::2] = c.string_at(u + r * s, w // 2), c.string_at(v + r * s, w // 2)
                    md5.update(b)
        U.av_frame_unref(fr)


err = 0
while F.av_read_frame(fmt, pkt) >= 0 and not err:
    if i32(pkt.value, 36) == idx:
        while (rc := A.avcodec_send_packet(ctx, pkt)) == AGAIN:
            drain()
        err = rc if rc < 0 else 0
        drain()
    A.av_packet_unref(pkt)
A.avcodec_send_packet(ctx, None)
drain()
wall, r1 = time.monotonic() - t0, resource.getrusage(resource.RUSAGE_SELF)
cpu = r1.ru_utime + r1.ru_stime - r0.ru_utime - r0.ru_stime
print(f"{sys.argv[2]}: {n} frames, (w, h, format) {info}, error {err}, clock {wall:.2f} s, processor {cpu:.2f} s", md5.hexdigest() if md5 else "")
