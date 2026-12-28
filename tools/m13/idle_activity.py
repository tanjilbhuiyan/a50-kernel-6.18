#!/usr/bin/env python3
# What keeps the phone busy with the screen off: 40 s of CPU time, interrupts, storage writes and new processes.
import glob, os, sys, time
OUT = '/run/a50-idle.txt'; S = 40
def rd(p):
    try: return open(p).read()
    except OSError: return ''
def procs():
    r = {}
    for d in glob.glob('/proc/[0-9]*'):
        s = rd(d + '/stat')
        if not s: continue
        n = s[s.index('(')+1:s.rindex(')')]; f = s[s.rindex(')')+2:].split()
        w = [l for l in rd(d + '/io').splitlines() if l.startswith('write_bytes')]
        r[int(d[6:])] = (n, int(f[11]) + int(f[12]), int(w[0].split()[1]) if w else 0)
    return r
def irqs():
    L = rd('/proc/interrupts').splitlines(); c = len(L[0].split()); r = {}
    for l in L[1:]:
        k, _, v = l.partition(':'); f = v.split(); r[k.strip() + ' ' + ' '.join(f[c:])[-46:]] = sum(int(x) for x in f[:c] if x.isdigit())
    return r
def disk(): return {f[2]: (int(f[7]), int(f[9])) for f in (l.split() for l in rd('/proc/diskstats').splitlines()) if f[2] in ('sda', 'sda32', 'mmcblk2', 'zram0')}
def misc():
    st = rd('/proc/stat').splitlines(); g = lambda k: int([l for l in st if l.startswith(k + ' ')][0].split()[1])
    idle = sum(int(rd(p) or 0) for p in glob.glob('/sys/devices/system/cpu/cpu*/cpuidle/state*/time'))
    return g('ctxt'), g('processes'), idle
def top(a, b, i, n):
    d = sorted(((b[k][i] - a[k][i] if k in a else b[k][i], b[k][0], k) for k in b), reverse=True)
    return [x for x in d[:n] if x[0] > 0]
blank = '/sys/class/graphics/fb0/blank'; t = 0
for _ in range(90):
    t = t + 1 if rd(blank).strip() == '4' else 0
    if t >= 5: break
    time.sleep(1)
else: open(OUT, 'w').write('screen did not go dark\nEND\n'); sys.exit(1)
p0, i0, d0, m0, k0 = procs(), irqs(), disk(), misc(), len(rd('/dev/null'))
time.sleep(S)
p1, i1, d1, m1 = procs(), irqs(), disk(), misc()
with open(OUT, 'w') as o:
    o.write(f'screen {rd(blank).strip()}, {S} s; context switches/s {(m1[0]-m0[0])//S}, new processes {m1[1]-m0[1]}, CPU idle {100*(m1[2]-m0[2])/(8*S*1e6):.1f} %\n')
    o.write('CPU ms: ' + ', '.join(f'{n}[{k}] {v*10}' for v, n, k in top(p0, p1, 1, 22)) + '\n')
    o.write('written KB: ' + ', '.join(f'{n}[{k}] {v//1024}' for v, n, k in top(p0, p1, 2, 10)) + '\n')
    o.write('disk writes, KB: ' + ', '.join(f'{k} {d1[k][0]-d0[k][0]}, {(d1[k][1]-d0[k][1])//2}' for k in d1) + '\n')
    for v, k in sorted(((i1[k] - i0.get(k, 0), k) for k in i1), reverse=True)[:22]:
        if v: o.write(f'irq {v/S:.1f}/s {k}\n')
    o.write('END\n')
