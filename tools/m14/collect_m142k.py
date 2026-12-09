#!/usr/bin/env python3
"""Observe schedutil and stock-derived caps under bounded real CPU load."""

from contextlib import contextmanager
import os
from pathlib import Path
import signal
import subprocess
import sys
import time


CPU = Path('/sys/devices/system/cpu')
THERMAL = Path('/sys/class/thermal')
BAT_TEMP = Path('/sys/class/power_supply/battery/temp')
PMU = Path('/sys/module/exynos_pmu/parameters')
CPU_STOP_MC = 85000
BATTERY_STOP_DC = 430
WORKER = '''
import os, sys, time
os.sched_setaffinity(0, {int(sys.argv[1])})
deadline = float(sys.argv[2])
while time.monotonic() < deadline:
    for i in range(16384):
        pass
'''


def uptime():
    return float(Path('/proc/uptime').read_text().split()[0])


def log(event, detail):
    print(f'M142K_{event} t={uptime():.2f} {detail}', flush=True)


class Policy:
    def __init__(self, first_cpu, zone_type, minimum, maximum, capped, release):
        self.name = f'policy{first_cpu}'
        self.path = CPU / 'cpufreq' / self.name
        self.cpus = range(first_cpu, first_cpu + 4)
        self.minimum = minimum
        self.maximum = maximum
        self.capped = capped
        self.release = release
        self.zone, = (p for p in THERMAL.glob('thermal_zone*')
                      if (p / 'type').read_text().strip() == zone_type)
        self.cooling, = {p.resolve() for p in self.zone.glob('cdev[0-9]*')
                         if p.is_symlink() and (p / 'type').read_text().strip()
                         == f'cpufreq-cpu{first_cpu}'}
        actual = ((self.path / 'scaling_governor').read_text().strip(),
                  self.read_freq('scaling_min_freq'), self.limit())
        if actual != ('schedutil', minimum, maximum) or self.state() != 0:
            raise RuntimeError(f'{self.name} unexpected initial settings: {actual}, state={self.state()}')

    def read_freq(self, name):
        return int((self.path / name).read_text())

    def limit(self):
        return self.read_freq('scaling_max_freq')

    def state(self):
        return int((self.cooling / 'cur_state').read_text())

    def temperature(self):
        return int((self.zone / 'temp').read_text())

    def ticks(self, rate):
        stats = dict(line.split() for line in (self.path / 'stats/time_in_state').read_text().splitlines())
        return int(stats[str(rate)])


def temperatures(policies):
    cpu = tuple(policy.temperature() for policy in policies)
    battery = int(BAT_TEMP.read_text())
    if not all(0 < temp < CPU_STOP_MC for temp in cpu) or not 50 < battery < BATTERY_STOP_DC:
        raise RuntimeError(f'temperature cutoff or missing telemetry: cpu_mc={cpu} battery_dc={battery}')
    return cpu, battery


@contextmanager
def load(cpus, duration):
    children = []
    deadline = time.monotonic() + duration
    try:
        for cpu in cpus:
            children.append(subprocess.Popen([sys.executable, '-I', '-c', WORKER, str(cpu), str(deadline)]))
        yield deadline
    finally:
        for child in children:
            if child.poll() is None:
                child.kill()
        for child in children:
            result = child.wait(timeout=3)
            if result not in (0, -signal.SIGKILL):
                raise RuntimeError(f'load worker exited with status {result}')


def peak(policy, policies):
    os.sched_setaffinity(0, {5 if policy.name == 'policy0' else 1})
    ticks_before = policy.ticks(policy.maximum)
    high = 0
    with load([policy.cpus[1]], 2.5) as deadline:
        while time.monotonic() < deadline:
            temperatures(policies)
            high = max(high, policy.read_freq('scaling_cur_freq'))
            if policy.ticks(policy.maximum) > ticks_before:
                break
            time.sleep(0.07)
    delta = policy.ticks(policy.maximum) - ticks_before
    log('PEAK', f'{policy.name} highest_sample_khz={high} target_khz={policy.maximum} max_ticks={delta}')


def heat(policy, policies):
    os.sched_setaffinity(0, {5 if policy.name == 'policy0' else 1})
    peak_temp = policy.temperature()
    limited = False
    with load(policy.cpus, 45) as deadline:
        next_log = time.monotonic()
        while time.monotonic() < deadline:
            cpu, battery = temperatures(policies)
            actual = cpu[policies.index(policy)]
            peak_temp = max(peak_temp, actual)
            limit, state = policy.limit(), policy.state()
            if limit == policy.capped and state > 0:
                log('CAP', f'{policy.name} actual_mc={actual} max_khz={limit} cooling_state={state}')
                limited = True
                break
            if time.monotonic() >= next_log:
                log('HEAT', f'{policy.name} cpu_mc={cpu} battery_dc={battery} max_khz={limit} state={state}')
                next_log += 5
            time.sleep(0.15)
    if not limited:
        log('CAP_UNVERIFIED', f'{policy.name} peak_mc={peak_temp} after bounded workload')
    elif wait_cool(policy, policies, 60):
        log('RELEASE', f'{policy.name} actual_mc={policy.temperature()} max_khz={policy.limit()}')
    else:
        log('RELEASE_UNVERIFIED', f'{policy.name} actual_mc={policy.temperature()} max_khz={policy.limit()}')


def wait_cool(policy, policies, duration):
    deadline = time.monotonic() + duration
    while time.monotonic() < deadline:
        temperatures(policies)
        if policy.temperature() < policy.release and policy.limit() == policy.maximum and policy.state() == 0:
            return True
        time.sleep(0.5)
    return False


def idle_snapshot():
    c2 = [int((CPU / f'cpu{cpu}/cpuidle/state1/usage').read_text()) for cpu in range(8)]
    c3 = int((PMU / 'cpd_cl1_success').read_text())
    log('IDLE_COUNTERS', f'c2={c2} c3_success={c3}')


def main():
    if not os.uname().release.startswith('6.18'):
        raise RuntimeError('expected the 6.18 test kernel')
    os.sched_setaffinity(0, {1})
    while uptime() < 120:
        time.sleep(1)
    if uptime() > 220:
        raise RuntimeError('launch too late for the workload and cooldown window')
    policies = [Policy(0, 'little-thermal', 403000, 1742000, 1326000, 76000),
                Policy(4, 'big-thermal', 936000, 2314000, 2080000, 76000)]
    cpu, battery = temperatures(policies)
    log('START', f'cpu_mc={cpu} battery_dc={battery} cpu_stop_mc={CPU_STOP_MC} battery_stop_dc={BATTERY_STOP_DC}')
    idle_snapshot()
    for policy in reversed(policies):
        peak(policy, policies)
    os.sched_setaffinity(0, {1})
    before = [policy.ticks(policy.minimum) for policy in policies]
    time.sleep(25)
    for policy, original in zip(policies, before):
        log('MIN', f'{policy.name} target_khz={policy.minimum} min_ticks={policy.ticks(policy.minimum) - original}')
    for policy in reversed(policies):
        if not all(wait_cool(p, policies, 40) for p in policies):
            raise RuntimeError('cooldown prerequisite for next sustained load was not met')
        heat(policy, policies)
    idle_snapshot()
    log('LOAD_DONE', 'all test workers stopped; waiting for the normal timed dump')


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.SubprocessError) as error:
        log('ABORT', str(error))
        sys.exit(1)
