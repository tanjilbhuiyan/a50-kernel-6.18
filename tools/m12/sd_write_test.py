#!/usr/bin/env python3
"""M15.3: write test with compare on UNPARTITIONED space of the microSD card. OVERWRITES that space.
Needs the owner's go for this card. usage: sd_write_test.py OFFSET_MB SIZE_MB

Refuses if a partition reaches into the area or if the card is in use (O_EXCL). Hashes everything up to the end of the
last partition before and after. Takes 1-3 minutes: run it detached with its output in a file.
"""
import glob, hashlib, mmap, os, re, sys, time
CARD = os.path.basename(glob.glob("/sys/devices/platform/soc@0/13550000.mmc/mmc_host/mmc*/mmc*:*/block/mmcblk*")[0])
DEV, S, MB = "/dev/" + CARD, "/sys/block/" + CARD, 1 << 20
off, size = int(sys.argv[1]) * MB, int(sys.argv[2]) * MB
rd = lambda f: int(open(f).read())
total = rd(S + "/size") * 512
end = max([(rd(p + "/start") + rd(p + "/size")) * 512 for p in glob.glob(f"{S}/{CARD}p*")], default=0)
print(f"card {total // MB} MB, partitions end at {end // MB} MB, test area {off // MB}-{(off + size) // MB} MB")
assert CARD not in open("/proc/mounts").read(), "card is mounted"
assert end and off >= end + 1024 * MB and off + size <= total - 1024 * MB, "area not clearly free"
T = "/sys/kernel/tracing/"
def put(f, v): open(T + f, "w").write(v)
def drop(): os.sync(); open("/proc/sys/vm/drop_caches", "w").write("1")
def parts():
    drop(); h, n = hashlib.sha256(), end
    with open(DEV, "rb", buffering=0) as f:
        while n: b = f.read(min(n, 4 * MB)); h.update(b); n -= len(b)
    return h.hexdigest()[:16]
N = 4 * MB; base = os.urandom(N - 8); buf = mmap.mmap(-1, N)
chunk = lambda i: i.to_bytes(8, "little") + base
before = parts()
fd = os.open(DEV, os.O_RDWR | os.O_DIRECT | os.O_EXCL)
put("trace", ""); put("events/mmc/mmc_request_done/filter", "data_err != 0 || cmd_err != 0 || stop_err != 0")
put("events/mmc/mmc_request_done/enable", "1"); put("tracing_on", "1")
try:
    old = 0
    for i in range(0, size // N, 8): os.preadv(fd, [buf], off + i * N); old += any(buf[:]) and buf[:] != b"\xff" * N
    print(f"area held data before: {old} of {len(range(0, size // N, 8))} samples")
    t, slow = time.monotonic(), 0
    for i in range(size // N):
        buf[:] = chunk(i); a = time.monotonic(); assert os.pwritev(fd, [buf], off + i * N) == N; slow = max(slow, time.monotonic() - a)
    os.fsync(fd); w = time.monotonic() - t
    drop(); bad, t = 0, time.monotonic()
    for i in range(size // N): assert os.preadv(fd, [buf], off + i * N) == N; bad += buf[:] != chunk(i)
    r = time.monotonic() - t
finally:
    os.close(fd); err = open(T + "trace").read().count("mmc_request_done:")
    put("events/mmc/mmc_request_done/enable", "0"); put("events/mmc/mmc_request_done/filter", "0"); put("trace", "")
after = parts()
print(f"write {size / MB / w:.0f} MB/s ({w:.1f} s, slowest 4 MB {slow * 1000:.0f} ms), read back {size / MB / r:.0f} MB/s")
print(f"wrong blocks {bad} of {size // N}, failed requests {err}")
print(f"partition area {before} -> {after}: {'unchanged' if before == after else 'CHANGED'}")
