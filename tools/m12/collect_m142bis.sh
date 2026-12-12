#!/bin/sh
# M14.2/M14.4 bisect probe: does this build APPLY explicit CPU frequency requests? One userspace request per cluster,
# verified with the PMU cycle counter (tools/m14/cpu_mhz.py).
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m142bis.txt; : > "$OUT" 2>/dev/null
log() { printf 'M142BIS_%s\n' "$*" | tee -a "$OUT"; }
abort() { log "ABORT $*"; exit 1; }
gate=/sys/module/clk_acpm/parameters/armed_mask
[ "$(cat "$gate")" = 0 ] || abort 'expected m142e with its test gate closed'
trap 'printf "0\n" > "$gate"' EXIT
trap 'exit 1' INT TERM HUP
i=0; while [ "$(systemctl is-system-running 2>/dev/null)" != running ] && [ $i -lt 60 ]; do sleep 2; i=$((i + 1)); done
cat > /run/m142bis-cpu_mhz.py <<'CPU_MHZ_EOF'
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
CPU_MHZ_EOF
measure() {
    result=$(python3 -I /run/m142bis-cpu_mhz.py "$1") || return 1
    case "$result" in *' mhz='*) printf '%s\n' "$result";; *) return 1;; esac
}

log "START kernel=$(uname -r) uptime=$(cut -d. -f1 /proc/uptime)"
for pair in '0 1 4 910000' '4 7 8 1248000'; do
    set -- $pair
    policy=/sys/devices/system/cpu/cpufreq/policy$1
    cpu=$2 mask=$3 rate=$4
    [ "$(cat "$policy/scaling_governor")" = userspace ] || abort "policy$1 is not on userspace"
    before=$(measure "$cpu") || abort "policy$1 baseline PMU sample failed"
    log "BASELINE policy$1 measured=[$before]"
    printf '%s\n' "$mask" > "$gate" || abort "cannot arm policy$1"
    [ "$(cat "$gate")" = "$mask" ] || abort "policy$1 gate readback mismatch"
    printf '%s\n' "$rate" > "$policy/scaling_setspeed"
    write_rc=$?
    printf '0\n' > "$gate" || abort "cannot disarm policy$1"
    after=$(measure "$cpu") || abort "policy$1 post-request PMU sample failed"
    log "REQUEST policy$1 req_khz=$rate write_rc=$write_rc cached=$(cat "$policy/scaling_cur_freq") measured=[$after]"
done
dmesg | awk '/acpm-clk: cpucl[01].*sent to ACPM:/ { print "M142BIS_FW " $0 }' | tee -a "$OUT"
log "DONE uptime=$(cut -d. -f1 /proc/uptime)"
