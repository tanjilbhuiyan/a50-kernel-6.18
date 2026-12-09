#!/usr/bin/env python3
"""Measure the effective clock of one CPU with the ARM PMU cycle counter (no clock or CMU register access).

A busy loop runs pinned to the CPU; two per-task perf counters run alongside it: CPU cycles on the PMU that
owns this CPU (raw ARMv8 event 0x11 on /sys/bus/event_source/devices/armv8_cortex_*; a generic hardware cycles
event binds to only one PMU on big.LITTLE and reads 0 on the other cluster, m142b) and the software task clock (ns the task was actually on the CPU). MHz = cycles / task-clock-ns * 1000, so preemption
and idle do not distort the result. Prints one line: 'cpu=N mhz=M samples=a,b,c' (median of three ~0.4 s
samples) or 'cpu=N error=...'.

Usage: python3 -I cpu_mhz.py CPU
"""
import ctypes
import os
import struct
import sys
import time

NR_PERF_EVENT_OPEN = 241          # arm64
PERF_TYPE_SOFTWARE = 1
PERF_COUNT_SW_TASK_CLOCK = 1
ARMV8_CPU_CYCLES = 0x11
PMU_DIR = '/sys/bus/event_source/devices'
ATTR_SIZE = 128

libc = ctypes.CDLL(None, use_errno=True)
libc.syscall.restype = ctypes.c_long


def open_counter(typ, config):
    attr = bytearray(ATTR_SIZE)
    struct.pack_into('<IIQ', attr, 0, typ, ATTR_SIZE, config)   # type, size, config
    # flags word at offset 40: all zero = enabled from creation, counts user and kernel
    buf = (ctypes.c_char * ATTR_SIZE).from_buffer(attr)
    fd = libc.syscall(NR_PERF_EVENT_OPEN, buf, 0, -1, -1, 0)   # this task, any CPU, no group
    if fd < 0:
        raise OSError(ctypes.get_errno(), os.strerror(ctypes.get_errno()))
    return fd


def cpu_list(text):
    cpus = set()
    for part in text.strip().split(','):
        a, _, b = part.partition('-')
        cpus.update(range(int(a), int(b or a) + 1))
    return cpus


def pmu_type(cpu):
    """perf type of the core PMU whose 'cpus' list contains this CPU."""
    for name in sorted(os.listdir(PMU_DIR)):
        cpus = os.path.join(PMU_DIR, name, 'cpus')
        if name.startswith('armv8_') and os.path.exists(cpus) and cpu in cpu_list(open(cpus).read()):
            return name, int(open(os.path.join(PMU_DIR, name, 'type')).read())
    raise OSError('no armv8 PMU lists cpu %d' % cpu)


def value(fd):
    return struct.unpack('<Q', os.read(fd, 8))[0]


def sample(cyc, clk, seconds):
    c0, t0 = value(cyc), value(clk)
    end = time.monotonic() + seconds
    x = 0
    while time.monotonic() < end:
        for i in range(2000):
            x += i
    c1, t1 = value(cyc), value(clk)
    return (c1 - c0) * 1000.0 / max(t1 - t0, 1)


def main():
    cpu = int(sys.argv[1])
    try:
        os.sched_setaffinity(0, {cpu})
        pmu, typ = pmu_type(cpu)
        cyc = open_counter(typ, ARMV8_CPU_CYCLES)
        clk = open_counter(PERF_TYPE_SOFTWARE, PERF_COUNT_SW_TASK_CLOCK)
        sample(cyc, clk, 0.2)                     # warm-up: let idle exit and any governor settle
        s = sorted(sample(cyc, clk, 0.4) for _ in range(3))
        print('cpu=%d mhz=%.0f samples=%s pmu=%s' % (cpu, s[1], ','.join('%.0f' % v for v in s), pmu))
    except Exception as e:  # noqa: BLE001 - report any failure as data
        print('cpu=%d error=%s' % (cpu, e))


if __name__ == '__main__':
    main()
