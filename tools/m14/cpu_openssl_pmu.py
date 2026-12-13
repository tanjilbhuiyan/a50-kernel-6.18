#!/usr/bin/env python3
"""Measure SHA-256 throughput and PMU cycles on the same pinned workload."""

import argparse
from contextlib import ExitStack
import ctypes
import os
from pathlib import Path
import platform
import struct
import subprocess
import sys
import tempfile
import time

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cpu_mhz


def open_counter(pid, pmu, event):
    attr = bytearray(cpu_mhz.ATTR_SIZE)
    struct.pack_into('<IIQ', attr, 0, pmu, len(attr), event)
    buf = (ctypes.c_char * len(attr)).from_buffer(attr)
    fd = cpu_mhz.libc.syscall(cpu_mhz.NR_PERF_EVENT_OPEN, buf, pid, -1, -1, 0)
    if fd < 0:
        error = ctypes.get_errno()
        raise OSError(error, os.strerror(error))
    return fd


def sensors():
    cpu_zones = {}
    for zone in Path('/sys/class/thermal').glob('thermal_zone*'):
        match (zone / 'type').read_text().strip().lower():
            case 'big' | 'big-thermal': cpu_zones['big_mc'] = zone / 'temp'
            case 'little' | 'little-thermal': cpu_zones['little_mc'] = zone / 'temp'
    if len(cpu_zones) != 2:
        raise RuntimeError('missing BIG or LITTLE temperature sensor')
    return {**cpu_zones, 'battery_dc': Path('/sys/class/power_supply/battery/temp')}


def temperatures(paths):
    values = {name: int(path.read_text()) for name, path in paths.items()}
    if any(temp <= 0 for temp in values.values()):
        raise RuntimeError(f'invalid temperature reading: {values}')
    return values


def stop(process):
    if process.poll() is None:
        process.kill()
    process.wait(timeout=3)


def bench(cpus):
    paths = sensors()
    start_temp = temperatures(paths)
    print(f'CPU_BENCH kernel={platform.release()} cpus={cpus} start={start_temp}', flush=True)
    if max(start_temp['big_mc'], start_temp['little_mc']) > 55000 or start_temp['battery_dc'] >= 400:
        raise RuntimeError('device is too warm for a matched thermal start')
    peaks = dict(start_temp)
    jobs = []
    with ExitStack() as stack:
        for cpu in cpus:
            out = stack.enter_context(tempfile.TemporaryFile(mode='w+t', dir='/run'))
            proc = subprocess.Popen([
                'sh', '-c', 'read -r token && [ "$token" = start ] && '
                'exec openssl speed -elapsed -seconds 5 -bytes 8192 -mr sha256',
            ], stdin=subprocess.PIPE, stdout=out, stderr=subprocess.STDOUT)
            stack.callback(stop, proc)
            stack.callback(proc.stdin.close)
            os.sched_setaffinity(proc.pid, {cpu})
            _, pmu = cpu_mhz.pmu_type(cpu)
            cycles = open_counter(proc.pid, pmu, cpu_mhz.ARMV8_CPU_CYCLES)
            stack.callback(os.close, cycles)
            task_time = open_counter(proc.pid, cpu_mhz.PERF_TYPE_SOFTWARE, cpu_mhz.PERF_COUNT_SW_TASK_CLOCK)
            stack.callback(os.close, task_time)
            jobs.append((cpu, proc, out, cycles, task_time))

        deadline = time.monotonic() + 8
        for _, proc, _, _, _ in jobs:
            proc.stdin.write(b'start\n')
            proc.stdin.close()
        while any(proc.poll() is None for _, proc, _, _, _ in jobs):
            values = temperatures(paths)
            peaks = {name: max(peaks[name], value) for name, value in values.items()}
            if max(values['big_mc'], values['little_mc']) >= 85000 or values['battery_dc'] >= 430:
                raise RuntimeError(f'workload stopped at thermal cutoff: {values}')
            if time.monotonic() >= deadline:
                raise RuntimeError('workload exceeded the eight-second deadline')
            time.sleep(0.1)

        total = 0
        for cpu, proc, out, cycles, task_time in jobs:
            out.seek(0)
            lines = out.read().splitlines()
            fields = [line.split(':') for line in lines if line.startswith('+F:')]
            if proc.returncode or len(fields) != 1 or fields[0][2] != 'sha256':
                raise RuntimeError(f'CPU {cpu} OpenSSL failed ({proc.returncode}): {lines}')
            rate = float(fields[0][3])
            count, ns = cpu_mhz.value(cycles), cpu_mhz.value(task_time)
            if count <= 0 or ns <= 0:
                raise RuntimeError(f'CPU {cpu} has invalid PMU counters: {count}, {ns}')
            total += rate
            print(f'CPU_RESULT cpu={cpu} sha256_bytes_per_s={rate:.0f} pmu_mhz={1000*count/ns:.1f} '
                  f'cycles={count} task_ns={ns}')
        print(f'CPU_BENCH_DONE sha256_total_bytes_per_s={total:.0f} peak={peaks}', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cpus', nargs='+', type=int)
    args = parser.parse_args()
    if platform.machine() != 'aarch64' or args.cpus not in ([7], [1, 7]):
        parser.error('run on the A50 with CPU 7 or the pair 1 7')
    try:
        bench(args.cpus)
    except (OSError, RuntimeError, ValueError, subprocess.SubprocessError) as exc:
        sys.exit(str(exc))
