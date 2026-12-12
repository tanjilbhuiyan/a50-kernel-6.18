#!/usr/bin/env python3
"""Stock 4.14 reference ramp for M14.2: same A73 load ladder as the 6.18 m142q test, reading the stock thermal/freq view."""
import os
from pathlib import Path
import subprocess
import sys
import time

TZ = Path('/sys/class/thermal/thermal_zone0')          # BIG on stock
POL = Path('/sys/devices/system/cpu/cpufreq/policy4')
WORKER = '''
import os, sys, time
os.sched_setaffinity(0, {int(sys.argv[1])})
d = float(sys.argv[2])
while time.monotonic() < d:
    for i in range(16384):
        pass
'''


def up():
    return float(Path('/proc/uptime').read_text().split()[0])


def log(e, d):
    print(f'STOCKR_{e} t={up():.2f} {d}', flush=True)


def tis():
    d = {}
    for line in POL.joinpath('stats/time_in_state').read_text().splitlines():
        k, v = line.split()
        d[int(k)] = int(v)
    return d


def states():
    return [(c.name, c.joinpath('cur_state').read_text().strip())
            for c in TZ.glob('cdev[0-9]*') if c.is_dir()]


def main():
    log('START', f'policy={TZ.joinpath("policy").read_text().strip()} '
                 f'sustainable={TZ.joinpath("sustainable_power").read_text().strip()} '
                 f'temp_mc={TZ.joinpath("temp").read_text().strip()} states={states()}')
    before = tis()
    peak = 0
    for cores in (1, 2, 3):
        deadline = time.monotonic() + 15
        kids = [subprocess.Popen([sys.executable, '-I', '-c', WORKER, str(4 + i), str(deadline)]) for i in range(cores)]
        nxt = time.monotonic()
        try:
            while time.monotonic() < deadline:
                t = int(TZ.joinpath('temp').read_text())
                peak = max(peak, t)
                if t >= 84000:
                    log('CUTOFF', f'temp_mc={t}')
                    break
                if time.monotonic() >= nxt:
                    log('HEAT', f'cores={cores} temp_mc={t} '
                                f'cur_khz={POL.joinpath("scaling_cur_freq").read_text().strip()} states={states()}')
                    nxt += 4
                time.sleep(0.5)
        finally:
            for k in kids:
                if k.poll() is None:
                    k.kill()
            for k in kids:
                k.wait(timeout=3)
        log('RAMP', f'cores={cores} done temp_mc={TZ.joinpath("temp").read_text().strip()}')
    after = tis()
    top = max(after)
    log('SUMMARY', f'peak_mc={peak} max_khz={top} max_ticks_delta={after[top] - before.get(top, 0)} '
                   f'at_2080_delta={after.get(2080, 0) - before.get(2080, 0)}')
    time.sleep(15)
    after2 = tis()
    log('IDLE', f'cur_khz={POL.joinpath("scaling_cur_freq").read_text().strip()} '
                f'temp_mc={TZ.joinpath("temp").read_text().strip()} states={states()} '
                f'min_ticks_delta={after2.get(min(after2), 0)}')


if __name__ == '__main__':
    main()
