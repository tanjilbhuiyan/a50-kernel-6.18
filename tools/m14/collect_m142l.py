#!/usr/bin/env python3
"""M14.2 physical cooling: slow load ramp with ftrace of thermal trips, cooling state and cpufreq limits.

The m142k run drove four A73 cores at once and the zone read jumped from ~43 C to the 85 C cutoff within
0.9 s, before any cap was observed. This collector ramps the load one core at a time (and one cluster at a
time), samples every 250 ms, and traces the thermal/cpufreq events so the trip -> cooling-device -> policy
limit chain is recorded even when the sampled zone value is coarse.
"""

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
LOG = Path('/var/log/m13')
CPU_STOP_MC = 85000
BATTERY_STOP_DC = 430
EVENTS = ('thermal:thermal_temperature', 'thermal:cdev_update', 'thermal:thermal_zone_trip',
          'power:cpu_frequency_limits', 'power:cpu_frequency')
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
    print(f'M142L_{event} t={uptime():.2f} {detail}', flush=True)


def tracefs():
    for path in (Path('/sys/kernel/tracing'), Path('/sys/kernel/debug/tracing')):
        if (path / 'events').is_dir():
            return path
    subprocess.run(['mount', '-t', 'debugfs', 'debugfs', '/sys/kernel/debug'], check=False)
    path = Path('/sys/kernel/debug/tracing')
    if (path / 'events').is_dir():
        return path
    raise RuntimeError('no tracefs (events directory missing)')


class Tracer:
    def __init__(self):
        self.root = tracefs()
        self.enabled = []
        (self.root / 'trace').write_text('')
        (self.root / 'buffer_size_kb').write_text('8192')
        for event in EVENTS:
            ctl = self.root / 'events' / event.replace(':', '/') / 'enable'
            if ctl.exists():
                ctl.write_text('1')
                self.enabled.append(event)
            else:
                log('TRACE_MISSING', event)
        (self.root / 'tracing_on').write_text('1')
        log('TRACE', f'root={self.root} events={",".join(self.enabled) or "none"}')

    def stop(self):
        (self.root / 'tracing_on').write_text('0')

    def dump(self, name):
        data = (self.root / 'trace').read_text(errors='replace').splitlines()
        LOG.mkdir(parents=True, exist_ok=True)
        out = LOG / f'm142l-{name}.txt'
        out.write_text('\n'.join(data) + '\n')
        keep = [line for line in data if 'thermal' in line or 'cpu_frequency' in line or 'cdev' in line]
        log('TRACE_DUMP', f'{out} lines={len(data)} relevant={len(keep)}')
        for line in keep[-40:]:
            print(f'  {line}', flush=True)


class Policy:
    def __init__(self, first_cpu, zone_type, minimum, maximum, capped, release):
        self.name = f'policy{first_cpu}'
        self.path = CPU / 'cpufreq' / self.name
        self.cpus = list(range(first_cpu, first_cpu + 4))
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


def ramp(policy, policies, seconds_per_step=12, max_cores=4):
    """Add one core at a time; stop as soon as the cap is applied or the cutoff is reached."""
    os.sched_setaffinity(0, {5 if policy.name == 'policy0' else 1})
    peak_temp = policy.temperature()
    for taken in range(1, max_cores + 1):
        log('RAMP', f'{policy.name} cores={taken} start_mc={policy.temperature()} '
                    f'max_khz={policy.limit()} state={policy.state()}')
        with load(policy.cpus[:taken], seconds_per_step) as deadline:
            next_log = time.monotonic()
            while time.monotonic() < deadline:
                cpu, battery = temperatures(policies)
                actual = cpu[policies.index(policy)]
                peak_temp = max(peak_temp, actual)
                limit, state = policy.limit(), policy.state()
                if limit == policy.capped and state > 0:
                    log('CAP', f'{policy.name} actual_mc={actual} max_khz={limit} cooling_state={state} '
                               f'cores={taken}')
                    return True, peak_temp
                if time.monotonic() >= next_log:
                    log('HEAT', f'{policy.name} cores={taken} cpu_mc={cpu} battery_dc={battery} '
                                f'max_khz={limit} state={state}')
                    next_log += 4
                time.sleep(0.25)
    log('CAP_UNVERIFIED', f'{policy.name} peak_mc={peak_temp} after the slow ramp')
    return False, peak_temp


def wait_cool(policy, policies, duration):
    deadline = time.monotonic() + duration
    while time.monotonic() < deadline:
        temperatures(policies)
        if policy.temperature() < policy.release and policy.limit() == policy.maximum and policy.state() == 0:
            return True
        time.sleep(0.5)
    return False


def main():
    if not os.uname().release.startswith('6.18'):
        raise RuntimeError('expected the 6.18 test kernel')
    os.sched_setaffinity(0, {1})
    while uptime() < 120:
        time.sleep(1)
    if uptime() > 200:
        raise RuntimeError('launch too late for the ramp and cooldown window')
    policies = [Policy(0, 'little-thermal', 403000, 1742000, 1326000, 76000),
                Policy(4, 'big-thermal', 936000, 2314000, 2080000, 76000)]
    cpu, battery = temperatures(policies)
    log('START', f'cpu_mc={cpu} battery_dc={battery} cpu_stop_mc={CPU_STOP_MC} battery_stop_dc={BATTERY_STOP_DC}')
    tracer = Tracer()
    try:
        for policy in reversed(policies):
            if not all(wait_cool(p, policies, 60) for p in policies):
                raise RuntimeError(f'cooldown prerequisite for {policy.name} not met')
            capped, peak = ramp(policy, policies)
            if capped:
                if wait_cool(policy, policies, 90):
                    log('RELEASE', f'{policy.name} actual_mc={policy.temperature()} max_khz={policy.limit()}')
                else:
                    log('RELEASE_UNVERIFIED',
                        f'{policy.name} actual_mc={policy.temperature()} max_khz={policy.limit()}')
            else:
                log('RAMP_END', f'{policy.name} peak_mc={peak}')
    finally:
        tracer.stop()
        tracer.dump(f'{int(uptime())}')
    os.sched_setaffinity(0, {1})
    log('LOAD_DONE', 'all test workers stopped; waiting for the normal timed dump')


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.SubprocessError) as error:
        log('ABORT', str(error))
        sys.exit(1)
