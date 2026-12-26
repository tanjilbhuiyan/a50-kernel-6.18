#!/usr/bin/env python3
"""Read-only look at what the GNSS chip reports, on the phone as root:  python3 - [ROUNDS] < gnss_nmea_peek.py

The UT bridge logs only "gnssNmeaCb: called". This scans the writable memory of gpsd and the vendor GNSS HAL for NMEA
sentences and prints satellites in view with their SNR (GSV), the fix mode (GSA) and quality / satellites used (GGA).
Positions, times, elevation and azimuth are never printed.
"""
import collections, os, re, sys, time

NMEA = re.compile(rb"\$(G[A-Z]|BD|QZ)(GSV|GSA|GGA|RMC),([ -)+-~]{0,100})\*([0-9A-F]{2})")


def pids():
    for p in filter(str.isdigit, os.listdir("/proc")):
        try:
            c = open(f"/proc/{p}/cmdline", "rb").read().split(b"\0")[0].decode()
        except OSError:
            continue
        if c.endswith(("gpsd", "gnss@2.0-service", "lomiri-location-serviced")):
            yield int(p), c.rsplit("/", 1)[-1]


def sentences(pid):
    with open(f"/proc/{pid}/maps") as maps, open(f"/proc/{pid}/mem", "rb", 0) as mem:
        for line in maps:
            r, perm = line.split()[:2]
            lo, hi = (int(x, 16) for x in r.split("-"))
            if not perm.startswith("rw") or hi - lo > 32 << 20 or "/dev/" in line:
                continue
            try:
                mem.seek(lo); data = mem.read(hi - lo)
            except (OSError, ValueError, OverflowError):
                continue
            for m in NMEA.finditer(data):
                body = m.group(0)[1:-3]; x = 0
                for b in body:
                    x ^= b
                if x == int(m.group(4), 16):
                    yield m.group(1).decode(), m.group(2).decode(), m.group(3).decode().split(",")


for n in range(int(sys.argv[1]) if len(sys.argv) > 1 else 3):
    for pid, name in pids():
        kinds = collections.Counter(); view = {}; snr = []; mode = collections.Counter(); fix = collections.Counter(); rmc = collections.Counter()
        for talker, kind, f in sentences(pid):
            kinds[talker + kind] += 1
            if kind == "GSV" and len(f) >= 3:
                view[talker] = max(view.get(talker, 0), int(f[2] or 0))
                snr += [int(f[i]) for i in range(6, len(f), 4) if f[i].isdigit()]
            elif kind == "GSA" and len(f) > 1:
                mode["fix mode " + f[1]] += 1
            elif kind == "GGA" and len(f) > 6:
                fix[f"quality {f[5]} used {f[6]}"] += 1
            elif kind == "RMC" and len(f) > 1:
                rmc["RMC " + f[1]] += 1
        print(n, name, dict(kinds), "in view", view, "SNR", sorted(snr, reverse=True)[:12], dict(mode), dict(fix), dict(rmc), flush=True)
    time.sleep(5)
