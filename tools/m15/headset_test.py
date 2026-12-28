#!/usr/bin/env python3
"""M15.4, on the phone as phablet: quiet beeps left, right, both; then record 8 s and play it back. Prints levels only."""
import array, math, os, subprocess, sys
R = 48000
def play(data): subprocess.run(['pacat', '--raw', f'--rate={R}', '--channels=2', '--format=s16le'], input=data, timeout=40)
def tone(left, right, f=600, ms=500, a=2500):
    out = array.array('h')
    for i in range(R * ms // 1000):
        v = int(a * math.sin(2 * math.pi * f * i / R)); out += array.array('h', (v * left, v * right))
    return out.tobytes()
gap = bytes(4 * R // 2)
play(gap + tone(1, 0) + gap + tone(0, 1) + gap + tone(1, 1, 900) + gap)
p = subprocess.Popen(['parecord', '--raw', f'--rate={R}', '--channels=1', '--format=s16le', '--device=source.primary-in'], stdout=subprocess.PIPE)
rec = b''
while len(rec) < 2 * R * 8: rec += p.stdout.read(9600)
p.terminate(); s = array.array('h', rec)
lv = [math.sqrt(sum(x * x for x in s[i:i + R // 2]) / (R // 2)) for i in range(0, len(s) - R // 2 + 1, R // 2)]
db = lambda v: round(20 * math.log10(max(v, 1) / 32768))
print('MIC level per half second dBFS:', *[db(v) for v in lv], '| peak', db(max(map(abs, s))), '| clipped', sum(abs(x) > 32700 for x in s), flush=True)
mono = array.array('h')
g = min(8.0, 6000 / max(max(map(abs, s)), 1))          # quiet playback, whatever the recording level was
for x in s: v = int(x * g); mono += array.array('h', (v, v))
play(tone(1, 1, 900, 200) + gap + mono.tobytes() + gap); print('PLAYED gain %.1f' % g)
