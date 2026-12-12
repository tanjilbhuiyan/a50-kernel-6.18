#!/usr/bin/env python3
"""M14.2 boot #2: BIG on power_allocator, LITTLE on step_wise, existing 2080 MHz/80 C cap kept as the guard.

Ramps the A73 cluster one core at a time while tracing thermal trips, cooling-device updates and cpufreq changes,
then reports: peak temperature, cap transitions (apply/release count), time spent at the capped and the max rate,
and whether the ~1 Hz flap of the trip-driven BIG loop changes under IPA.
"""

from contextlib import contextmanager
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import time

CPU = Path('/sys/devices/system/cpu')
THERMAL = Path('/sys/class/thermal')
BAT = Path('/sys/class/power_supply/battery/temp')
LOG = Path('/var/log/m13')
CPU_STOP_MC = 85000
WORKER = '''
import os, sys, time
os.sched_setaffinity(0, {int(sys.argv[1])})
d = float(sys.argv[2])
while time.monotonic() < d:
    for i in range(16384):
        pass
'''


def ticks(rate):
    for line in (CPU / 'cpufreq' / 'policy4' / 'stats' / 'time_in_state').read_text().splitlines():
        k, v = line.split()
        if int(k) * 1000 == rate:
            return int(v)
    return 0


def up():
    return float(Path('/proc/uptime').read_text().split()[0])


def log(e, d):
    print(f'M142R_{e} t={up():.2f} {d}', flush=True)


def zone(kind):
    return next(p for p in THERMAL.glob('thermal_zone*') if (p / 'type').read_text().strip() == kind)


class Tracer:
    def __init__(self):
        for root in (Path('/sys/kernel/tracing'), Path('/sys/kernel/debug/tracing')):
            if (root / 'events').is_dir():
                self.root = root
                break
        else:
            raise RuntimeError('no tracefs')
        (self.root / 'trace').write_text('')
        (self.root / 'buffer_size_kb').write_text('8192')
        self.events = []
        for ev in ('thermal/thermal_temperature', 'thermal/cdev_update', 'thermal/thermal_zone_trip',
                   'power/cpu_frequency'):
            ctl = self.root / 'events' / ev / 'enable'
            if ctl.exists():
                ctl.write_text('1')
                self.events.append(ev)
        (self.root / 'tracing_on').write_text('1')

    def stop(self, name):
        (self.root / 'tracing_on').write_text('0')
        data = (self.root / 'trace').read_text(errors='replace').splitlines()
        LOG.mkdir(parents=True, exist_ok=True)
        out = LOG / f'm142q-{name}.txt'
        out.write_text('\n'.join(data) + '\n')
        log('TRACE', f'{out} lines={len(data)} events={",".join(self.events)}')
        return out


@contextmanager
def load(cpus, seconds):
    deadline = time.monotonic() + seconds
    kids = [subprocess.Popen([sys.executable, '-I', '-c', WORKER, str(c), str(deadline)]) for c in cpus]
    try:
        yield deadline
    finally:
        for k in kids:
            if k.poll() is None:
                k.kill()
        for k in kids:
            k.wait(timeout=3)


def main():
    if not os.uname().release.startswith('6.18'):
        raise RuntimeError('expected the 6.18 test kernel')
    os.sched_setaffinity(0, {1})
    while up() < 120:
        time.sleep(1)
    big, little = zone('big-thermal'), zone('little-thermal')
    big_policy = CPU / 'cpufreq' / 'policy4'
    little_policy = CPU / 'cpufreq' / 'policy0'
    if big_policy.joinpath('scaling_governor').read_text().strip() != 'schedutil':
        raise RuntimeError('A73 is not on schedutil')
    log('START', f'cpu_mc=({little.joinpath("temp").read_text().strip()},{big.joinpath("temp").read_text().strip()}) '
                 f'bat_dc={BAT.read_text().strip()}')
    # IPA for BIG only
    (big / 'policy').write_text('power_allocator\n')
    time.sleep(1)
    pol = (big / 'policy').read_text().strip()
    log('GOV', f'big={pol} little={little.joinpath("policy").read_text().strip()}')
    if pol != 'power_allocator':
        raise RuntimeError('BIG did not switch to power_allocator')
    for f in ('k_pu', 'k_po', 'k_i', 'sustainable_power'):
        p = big / f
        if p.exists():
            log('IPA', f'{f}={p.read_text().strip()}')
    for c in [d for d in big.glob('cdev[0-9]*') if d.is_dir()]:
        if (c / 'type').read_text().strip() == 'cpufreq-cpu4':
            log('CDEV', f'{c.name} weight={c.joinpath("weight").read_text().strip()} '
                        f"trip={c.joinpath('trip_point').read_text().strip() if c.joinpath('trip_point').exists() else '?'}"')
    tracer = Tracer()
    t_max0, t_2080_0 = ticks(2314000), ticks(2080000)
    peak, capped, released, trace = 0, 0, 0, None
    try:
        for cores in (1, 2, 3):
            log('RAMP', f'cores={cores} temp_mc={big.joinpath("temp").read_text().strip()} '
                        f'max_khz={big_policy.joinpath("scaling_max_freq").read_text().strip()}')
            with load(range(4, 4 + cores), 15) as deadline:
                nxt = time.monotonic()
                while time.monotonic() < deadline:
                    t = int(big.joinpath('temp').read_text())
                    batt = int(BAT.read_text())
                    peak = max(peak, t)
                    if not (0 < t < CPU_STOP_MC) or not (50 < batt < 430):
                        raise RuntimeError(f'cutoff cpu_mc={t} battery_dc={batt}')
                    if time.monotonic() >= nxt:
                        log('HEAT', f'cores={cores} temp_mc={t} '
                                    f'max_khz={big_policy.joinpath("scaling_max_freq").read_text().strip()} '
                                    f'cur_khz={big_policy.joinpath("scaling_cur_freq").read_text().strip()} '
                                    f'cdev={[c.joinpath("cur_state").read_text().strip() for c in big.glob("cdev[0-9]*") if c.is_dir() and (c / "type").read_text().strip() == "cpufreq-cpu4"]}')
                        nxt += 5
                    time.sleep(0.25)
            if peak >= 80000:
                break
    finally:
        trace = tracer.stop(int(up()))
    data = Path(trace).read_text(errors='replace')
    capped = len(re.findall(r'cdev_update: type=cpufreq-cpu4 target=3', data))
    released = len(re.findall(r'cdev_update: type=cpufreq-cpu4 target=0', data))
    log('SUMMARY', f'peak_mc={peak} cap_apply={capped} cap_release={released} '
                   f'max_ticks={ticks(2314000) - t_max0} at_2080_ticks={ticks(2080000) - t_2080_0}')
    (big / 'policy').write_text('step_wise\n')
    log('DONE', f'big policy restored to {(big / "policy").read_text().strip()}')


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.SubprocessError) as e:
        log('ABORT', str(e))
        sys.exit(1)
