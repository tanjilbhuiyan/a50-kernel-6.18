#!/usr/bin/env python3
"""M17.1: encode raw NV12 frames on the video codec (V4L2, s5p-mfc-enc). Uses the helpers of mfc_decode_test.py beside it.

  PIX=H264|HEVC mfc_encode_test.py FRAMES.nv12 W H BITRATE OUT.es     every frame of the file once
  CTRL=ID:VALUE,...: more V4L2 controls (hexadecimal id)
  PKT=1: write each buffer with its length in front (VP8 has no start codes)
  REPEAT=N: N frames, the file only fills the buffers at first; for the speed
Never waits longer than 5 s without progress. The result is judged on the host (decode and compare with FRAMES.nv12).
"""
import os

src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "mfc_decode_test.py")).read().split("dev = node()")[0]
exec(compile(src.replace('"s5p-mfc-dec"', '"s5p-mfc-enc"').replace("no decoder", "no encoder"), "helpers", "exec"))
S_CTRL, S_PARM, ENCODER_CMD = ioc(3, 28, 8), ioc(3, 22, 204), ioc(3, 77, 40)
BITRATE, FRAME_RC = 0x009909CF, 0x009909D7

raw, W, H, rate = open(sys.argv[1], "rb").read(), int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4])
size = W * H * 3 // 2
frames = len(raw) // size
total = int(os.environ.get("REPEAT", frames))
fd = os.open(node(), os.O_RDWR | os.O_NONBLOCK)
set_fmt(fd, CAP, os.environ.get("PIX", "H264"), 2 << 20)
f = bytearray(208)
struct.pack_into("<I", f, 0, OUT)
struct.pack_into("<5I", f, 8, W, H, fourcc("NM12"), 1, 0)
f[8 + 180] = 2
fcntl.ioctl(fd, S_FMT, f)
(ysize, ystride), (csize, cstride) = (struct.unpack_from("<2I", f, 28 + 20 * p) for p in range(2))
print(f"input {W}x{H}: luma {ysize} stride {ystride}, chroma {csize} stride {cstride}", flush=True)
assert ystride == cstride == W, "FAIL stride"
fcntl.ioctl(fd, S_PARM, bytearray(struct.pack("<5I184x", OUT, 0, 0, 1, 30)))
more = [(int(c.split(":")[0], 16), int(c.split(":")[1])) for c in os.environ.get("CTRL", "").split(",") if c]
for cid, val in [(FRAME_RC, 1), (BITRATE, rate)] + more:
    fcntl.ioctl(fd, S_CTRL, bytearray(struct.pack("<Ii", cid, val)))
q_in, q_out = Queue(fd, OUT, 8, 2), Queue(fd, CAP, 6, 1)
for i in range(q_out.count):
    q_out.call(QBUF, i, [0])


def fill(i, n):
    o = n % frames * size
    q_in.maps[i][0][:W * H] = raw[o:o + W * H]
    q_in.maps[i][1][:W * H // 2] = raw[o + W * H:o + size]


for i in range(q_in.count):
    fill(i, i)
q_out.stream()
q_in.stream()
free, sent, got, out, errors, stopped = list(range(q_in.count)), 0, 0, [], 0, False
start = last = time.monotonic()
while got < total and time.monotonic() - last < 5:
    busy = False
    while free and sent < total:
        i = free.pop(0)
        if "REPEAT" not in os.environ and sent >= q_in.count:
            fill(i, sent)
        q_in.call(QBUF, i, [W * H, W * H // 2], sent)
        sent += 1
        busy = True
    if sent == total and not stopped:
        fcntl.ioctl(fd, ENCODER_CMD, bytearray(struct.pack("<I36x", 1)))
        stopped = True
    r = q_in.dequeue()
    if r:
        free.append(r[0])
        errors += bool(r[1] & 0x40)
        busy = True
    r = q_out.dequeue()
    if r:
        i, flags, stamp, used = r
        busy = True
        errors += bool(flags & 0x40)
        if used[0] == 0:
            print("end of stream buffer")
            break
        out.append(q_out.maps[i][0][:used[0]])
        got += len(out) > 1  # the first buffer is the stream header
        q_out.call(QBUF, i, [0])
    if busy:
        last = time.monotonic()
    else:
        time.sleep(0.0002)
secs = time.monotonic() - start
os.close(fd)
open(sys.argv[5], "wb").write(b"".join((struct.pack("<I", len(x)) if os.environ.get("PKT") else b"") + x for x in out))
print(f"header {len(out[0]) if out else 0} bytes, {got} of {total} frames, {sum(map(len, out))} bytes, error flags {errors}, {secs:.2f} s, {got / secs:.0f} per second")
