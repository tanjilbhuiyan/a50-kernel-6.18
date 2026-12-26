#!/usr/bin/env python3
"""Does the phone stop while idle? Sleeps 0.5 s in a loop and prints every wake-up that came more than 1 s late, with
the backlight, then the use of each CPU idle state. Read-only. usage: tick_gap.py SECONDS (run detached, no traffic)
"""
import glob, sys, time
m = time.monotonic
def idle():
    r = {}
    for d in glob.glob("/sys/devices/system/cpu/cpu[0-9]*/cpuidle/state*"):
        n = open(d + "/name").read().strip(); u, t = int(open(d + "/usage").read()), int(open(d + "/time").read())
        r[n] = [a + b for a, b in zip(r.get(n, [0, 0]), (u, t))]
    return r
bl = lambda: open("/sys/class/backlight/panel/brightness").read().strip()
s, i0, late, n = m(), idle(), 0, 0
print(f"start {s:.1f} backlight {bl()}", flush=True)
while m() - s < float(sys.argv[1]):
    a = m(); time.sleep(0.5); d = m() - a - 0.5; n += 1
    if d > 1: late += d; print(f"{a:.1f}: woke {d:.1f} s late, backlight {bl()}", flush=True)
i1 = idle()
print(f"end {m():.1f} backlight {bl()}: {n} ticks, {late:.1f} s lost")
for k in sorted(i1): print(f"  {k}: entered {i1[k][0] - i0[k][0]}, {(i1[k][1] - i0[k][1]) / 1e6:.1f} s over all CPUs")
