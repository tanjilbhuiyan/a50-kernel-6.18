#!/usr/bin/env python3
"""Measure the effective clock of one CPU with the ARM PMU cycle counter (no clock or CMU register access).

A busy loop runs pinned to the CPU; two per-task perf counters run alongside it: hardware CPU cycles and the
software task clock (ns the task was actually on the CPU). MHz = cycles / task-clock-ns * 1000, so preemption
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
PERF_TYPE_HARDWARE, PERF_TYPE_SOFTWARE = 0, 1
PERF_COUNT_HW_CPU_CYCLES, PERF_COUNT_SW_TASK_CLOCK = 0, 1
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
        cyc = open_counter(PERF_TYPE_HARDWARE, PERF_COUNT_HW_CPU_CYCLES)
        clk = open_counter(PERF_TYPE_SOFTWARE, PERF_COUNT_SW_TASK_CLOCK)
        sample(cyc, clk, 0.2)                     # warm-up: let idle exit and any governor settle
        s = sorted(sample(cyc, clk, 0.4) for _ in range(3))
        print('cpu=%d mhz=%.0f samples=%s' % (cpu, s[1], ','.join('%.0f' % v for v in s)))
    except Exception as e:  # noqa: BLE001 - report any failure as data
        print('cpu=%d error=%s' % (cpu, e))


if __name__ == '__main__':
    main()
