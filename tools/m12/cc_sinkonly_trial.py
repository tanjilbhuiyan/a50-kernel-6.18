#!/usr/bin/env python3
"""USB-C trial on 6.18 (owner present): does CC_CNTL1 = 0x84 (sink only) stop the SM5713 from offering itself as a source?

At the first unplug: 4 s with the present setting, then write 0x84, then 4 s again. Counts the CC state machine value
(PD_STATE0 bits 3:0) in both halves; a dual-role port alternates, a sink-only port must not. Then logs the attaches.
The write is not permanent: "undo" writes 0x80 back; a power-off resets the chip. usage: cc_sinkonly_trial.py run|undo
"""
import collections, sys, time
sys.argv, mode = [sys.argv[0], "0"], sys.argv[1]
exec(open("/run/cc_log.py").read().split("\nend = ")[0])   # fd, Smbus, rd(), up(), udc(), ROLE


def wr(reg, val):
    buf = (ctypes.c_uint8 * 34)(val)
    fcntl.ioctl(fd, 0x0720, Smbus(0, reg, 2, ctypes.addressof(buf)))


def say(*a):
    print(time.strftime("%T"), f"up={up():.1f}", *a, flush=True)


def sample(sec):
    c, seq, t = collections.Counter(), 0, time.monotonic() + sec
    old = None
    while time.monotonic() < t and rd(0x28) & 7 == 0:
        s = rd(0xD5) & 15
        c[s] += 1
        seq += s != old
        old = s
        time.sleep(0.004)
    return f"states {dict(c)} changes={seq}"


if mode == "undo":
    wr(0x29, 0x80)
    say(f"CC_CNTL1={rd(0x29):02x}")
    sys.exit()
say(f"armed CC_CNTL1={rd(0x29):02x} CC_STATUS={rd(0x28):02x} PD_STATE0={rd(0xD5):02x}")
end = time.monotonic() + 2400
while rd(0x28) & 7 and time.monotonic() < end:
    time.sleep(0.1)
if time.monotonic() < end:
    time.sleep(0.5)
    say(f"unplugged; CC_CNTL1={rd(0x29):02x}:", sample(4))
    wr(0x29, 0x84)
    say(f"wrote CC_CNTL1={rd(0x29):02x}")
    time.sleep(0.3)
    say("sink only:", sample(4))
last = None
while time.monotonic() < end:
    s = rd(0x28)
    key = f"CC_CNTL1={rd(0x29):02x} CC_STATUS={s:02x} STATUS1={rd(0x0B):02x} {ROLE.get(s & 7)} udc={udc()}"
    if key != last:
        say(key)
        last = key
    time.sleep(0.3)
