#!/usr/bin/env python3
"""M17.1: decode an H.264 clip on the video codec (V4L2, s5p-mfc) and compare every frame with a software decode.

  mfc_decode_test.py open                       only open and close the decoder: loads and starts the firmware
  mfc_decode_test.py CLIP.h264 CLIP.md5 W H     CLIP has access unit delimiters (x264 aud=1), CLIP.md5 is
                                                ffmpeg -i CLIP.h264 -pix_fmt nv12 -f framemd5 CLIP.md5
CLIP.pkt instead of CLIP.h264: packets with a 32-bit length before each one, format in PIX (H264 HEVC VP80 VP90 MPG2 MPG4).
TWICE=1 sends the first packet twice (mainline drops it after the header, except for H.264).
DUMP=FILE also writes the frames there as NV12.
NOSUM=1 skips the checksums and measures the speed. INPUT_KB sets the size of an input buffer (default 1024). Never waits longer than 5 s without progress. Prints PASS or FAIL.
"""
from ctypes import addressof, c_char as ctypes_char
import fcntl
import glob
import hashlib
import mmap
import os
import struct
import sys
import time

OUT, CAP = 10, 9  # V4L2_BUF_TYPE_VIDEO_{OUTPUT,CAPTURE}_MPLANE


def ioc(direction, nr, size):
    return direction << 30 | size << 16 | ord("V") << 8 | nr


G_FMT, S_FMT, REQBUFS, QUERYBUF = ioc(3, 4, 208), ioc(3, 5, 208), ioc(3, 8, 20), ioc(3, 9, 88)
QBUF, DQBUF, STREAMON, STREAMOFF = ioc(3, 15, 88), ioc(3, 17, 88), ioc(1, 18, 4), ioc(1, 19, 4)
G_CTRL, DECODER_CMD = ioc(3, 27, 8), ioc(3, 96, 72)
MIN_CAPTURE_BUFFERS = 0x00980927


def fourcc(s):
    return struct.unpack("<I", s.encode())[0]


def node():
    for d in sorted(glob.glob("/sys/class/video4linux/video*")):
        if open(d + "/name").read().strip() == "s5p-mfc-dec":
            return "/dev/" + os.path.basename(d)
    raise SystemExit("FAIL no decoder node")


def set_fmt(fd, typ, pix, size=0):
    f = bytearray(208)
    struct.pack_into("<I", f, 0, typ)
    struct.pack_into("<5I", f, 8, 0, 0, fourcc(pix), 1, 0)
    struct.pack_into("<I", f, 28, size)
    f[8 + 180] = 1 if typ == OUT else 2
    fcntl.ioctl(fd, S_FMT, f)


class Queue:
    def __init__(self, fd, typ, count, planes):
        self.fd, self.typ, self.planes = fd, typ, planes
        r = bytearray(struct.pack("<3I8x", count, typ, 1))
        fcntl.ioctl(fd, REQBUFS, r)
        self.count = struct.unpack_from("<I", r)[0]
        self.maps = []
        for i in range(self.count):
            _, pl = self.call(QUERYBUF, i)
            self.maps.append([mmap.mmap(fd, n, offset=off) for n, off in
                              (struct.unpack_from("<4xII", pl, 64 * p) for p in range(planes))])

    def call(self, req, index, used=(), stamp=0):
        pl = bytearray(64 * self.planes)
        for p, n in enumerate(used):
            struct.pack_into("<I", pl, 64 * p, n)
        arr = (ctypes_char * len(pl)).from_buffer(pl)
        b = bytearray(88)
        struct.pack_into("<2I", b, 0, index, self.typ)
        struct.pack_into("<2q", b, 24, stamp, 0)
        struct.pack_into("<IQI", b, 60, 1, addressof(arr), self.planes)
        fcntl.ioctl(self.fd, req, b)
        return b, pl

    def dequeue(self):
        try:
            b, pl = self.call(DQBUF, 0)
        except BlockingIOError:
            return None
        except OSError as e:
            if e.errno == 32:  # EPIPE: after the last buffer
                return None
            raise
        return (struct.unpack_from("<I", b)[0], struct.unpack_from("<I", b, 12)[0], struct.unpack_from("<q", b, 24)[0],
                [struct.unpack_from("<I", pl, 64 * p)[0] for p in range(self.planes)])

    def stream(self, on=True):
        fcntl.ioctl(self.fd, STREAMON if on else STREAMOFF, struct.pack("<i", self.typ))



dev = node()
t0 = time.monotonic()
fd = os.open(dev, os.O_RDWR | os.O_NONBLOCK)
print(f"opened {dev}: firmware loaded and started in {1000 * (time.monotonic() - t0):.0f} ms", flush=True)
if sys.argv[1:] == ["open"]:
    os.close(fd)
    print("PASS open")
    raise SystemExit
clip, want = open(sys.argv[1], "rb").read(), [l.split(",")[-1].strip() for l in open(sys.argv[2]) if not l.startswith("#")]
W, H = int(sys.argv[3]), int(sys.argv[4])
aud = b"\0\0\0\1\x09"
units = [aud + u for u in clip.split(aud)[1:]]
if sys.argv[1].endswith(".pkt"):
    units, pos = [], 0
    while pos < len(clip):
        n = struct.unpack_from("<I", clip, pos)[0]
        units.append(clip[pos + 4:pos + 4 + n])
        pos += 4 + n
if "TWICE" in os.environ:
    units.insert(0, units[0])
nosum = "NOSUM" in os.environ
print(f"clip: {len(units)} units, {len(want)} frames expected", flush=True)

set_fmt(fd, OUT, os.environ.get("PIX", "H264"), int(os.environ.get("INPUT_KB", 1024)) << 10)
set_fmt(fd, CAP, "NM12")
src = Queue(fd, OUT, 4, 1)
print(f"instance open, {src.count} input buffers", flush=True)
sent = 0


def send(i):
    global sent
    u = units[sent]
    src.maps[i][0][:len(u)] = u
    src.call(QBUF, i, [len(u)], sent)
    sent += 1


free = list(range(src.count))
send(free.pop(0))
src.stream()
f = bytearray(208)
struct.pack_into("<I", f, 0, CAP)
fcntl.ioctl(fd, G_FMT, f)
bw, bh = struct.unpack_from("<2I", f, 8)
(ysize, ystride), (csize, cstride) = (struct.unpack_from("<2I", f, 28 + 20 * p) for p in range(2))
c = bytearray(struct.pack("<Ii", MIN_CAPTURE_BUFFERS, 0))
fcntl.ioctl(fd, G_CTRL, c)
need = struct.unpack_from("<i", c, 4)[0]
print(f"header parsed: buffer {bw}x{bh}, luma {ysize} stride {ystride}, chroma {csize} stride {cstride}, min buffers {need}", flush=True)
assert ystride >= W and cstride >= W and ysize >= ystride * H and csize >= cstride * H // 2, "FAIL geometry"
dst = Queue(fd, CAP, need + 2, 2)
for i in range(dst.count):
    dst.call(QBUF, i, [0, 0])
dst.stream()
print(f"{dst.count} frame buffers, decoding", flush=True)

got, errors, hashing, stopped = [], 0, 0.0, False
start = last = time.monotonic()
while len(got) < len(want) and time.monotonic() - last < 5:
    busy = False
    while free and sent < len(units):
        send(free.pop(0))
        busy = True
    if sent == len(units) and not stopped:
        fcntl.ioctl(fd, DECODER_CMD, bytearray(struct.pack("<I68x", 1)))
        stopped = True
    r = src.dequeue()
    if r:
        errors += bool(r[1] & 0x40)
        free.append(r[0])
        busy = True
    r = dst.dequeue()
    if r:
        i, flags, stamp, used = r
        busy = True
        if used[0] == 0:
            print("end of stream buffer", flush=True)
            break
        h0 = time.monotonic()
        if nosum:
            got.append(want[len(got)])
            errors += bool(flags & 0x40)
            dst.call(QBUF, i, [0, 0])
            continue
        y, uv = dst.maps[i][0][:ystride * H], dst.maps[i][1][:cstride * H // 2]
        m = hashlib.md5()
        for data, stride, rows in ((y, ystride, H), (uv, cstride, H // 2)):
            data = data if stride == W else b"".join(data[k * stride:k * stride + W] for k in range(rows))
            m.update(data)
            if "DUMP" in os.environ:
                open(os.environ["DUMP"], "ab").write(data)
        got.append(m.hexdigest())
        errors += bool(flags & 0x40)
        hashing += time.monotonic() - h0
        dst.call(QBUF, i, [0, 0])
    if busy:
        last = time.monotonic()
    else:
        time.sleep(0.0002)
total = time.monotonic() - start
same = sum(a == b for a, b in zip(got, want))
bad = [k for k, (a, b) in enumerate(zip(got, want)) if a != b]
if nosum:
    print(f"speed: {len(got)} frames in {total:.3f} s, {len(got) / total:.0f} per second, not compared, error flags {errors}")
    os.close(fd)
    raise SystemExit
print(f"frames {len(got)} of {len(want)}, identical {same}, first different {bad[:5]}, error flags {errors}, "
      f"{total:.2f} s of which checksums {hashing:.2f} s")
for q in (src, dst):
    q.stream(False)
os.close(fd)
print("PASS decode" if same == len(want) == len(got) and not errors else "FAIL decode")
