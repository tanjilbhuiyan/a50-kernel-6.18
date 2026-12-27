#!/usr/bin/env python3
"""Compares a JPEG of tools/m17/jpegtest.c with the picture it drew: jpeg_check.py FILE WIDTH HEIGHT [inverted]"""
import subprocess, sys

name, w, h = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
inv = len(sys.argv) > 4
raw = subprocess.run(["ffmpeg", "-v", "error", "-xerror", "-i", name, "-pix_fmt", "yuvj420p", "-f", "rawvideo", "-"],
                     capture_output=True)
if raw.returncode or raw.stderr:
    sys.exit(f"FAIL decode: {raw.stderr.decode()[:300]}")
d = raw.stdout
if len(d) != w * h * 3 // 2:
    sys.exit(f"FAIL size: {len(d)} bytes, expected {w * h * 3 // 2}")
cb, cr = d[w * h:w * h * 5 // 4], d[w * h * 5 // 4:]
total = worst = bad = n = 0
for y in range(0, h, max(1, h // 240)):
    for x in range(0, w, max(1, w // 320)):
        want = 16 + x * 200 // w + (20 if (x // 16 + y // 16) % 8 == 0 else 0)
        want = 255 - want if inv else want
        e = abs(d[y * w + x] - want)
        total += e; worst = max(worst, e); bad += e > 12; n += 1
c = [abs(cr[(y // 2) * (w // 2) + w // 4] - (40 + (y // 2) * 176 // (h // 2))) for y in range(0, h, max(1, h // 240))]
b = max(abs(v - 128) for v in cb[::97])
print(f"{name}: brightness mean error {total / n:.2f}, worst {worst}, off by more than 12: {bad} of {n}; Cr worst {max(c)}, Cb worst {b}")
sys.exit(0 if total / n < 3 and bad < n / 100 and max(c) < 8 and b < 8 else "FAIL picture differs")
