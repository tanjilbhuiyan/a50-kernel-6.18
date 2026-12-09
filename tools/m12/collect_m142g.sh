#!/bin/sh
# M14.2 m142g (m142e images): every A53 and A73 level, one request per step, each verified by the cycle counter.
# cpufreq-dt on clk-acpm, default governor userspace (nothing changes a rate on its own), TEST armed_mask=0 at
# boot (requests logged, not sent). Steps:
#   1. record cpufreq/clk state and the boot-time (not sent) requests,
#   2. measure CPU0 and CPU4 with the PMU cycle counter (6.18 boot rates),
#   3. target = the stock A53 level just below the measured CPU0 rate,
#   4. armed_mask=0x4, ONE scaling_setspeed write on policy0, armed_mask=0 again,
#   5. measure CPU0 and CPU4 again, log the ACPM reply line.
set -u
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
out=/var/log/m13/m142g.txt; mkdir -p /var/log/m13; : > "$out"
log() { printf '%s\n' "$*" | tee -a "$out"; sync; }
up() { cut -d. -f1 /proc/uptime; }
p0=/sys/devices/system/cpu/cpufreq/policy0
p4=/sys/devices/system/cpu/cpufreq/policy4
gate=/sys/module/clk_acpm/parameters/armed_mask
cat > /run/cpu_mhz.py <<'PYEOF'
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
PYEOF
mhz() { python3 -I /run/cpu_mhz.py "$1"; }
while [ "$(up)" -lt 120 ]; do sleep 2; done
log "M142G_START uptime=$(up) kernel=$(uname -r)"
for p in "$p0" "$p4"; do
    [ -d "$p" ] || { log "M142G_ABORT no $p"; exit 1; }
    log "M142G_POLICY $(basename "$p") driver=$(cat "$p/scaling_driver") gov=$(cat "$p/scaling_governor") cpus=$(cat "$p/related_cpus") cur=$(cat "$p/scaling_cur_freq") min=$(cat "$p/cpuinfo_min_freq") max=$(cat "$p/cpuinfo_max_freq")"
done
log "M142G_GATE armed_mask=$(cat "$gate")"
dmesg | grep -a -E 'acpm-clk|cpufreq|cpufreq-dt|armv8-pmu|hw perfevents|acpm' | tail -20 | sed 's/^/    /' | tee -a "$out"
[ "$(cat "$p0/scaling_governor")" = userspace ] || { log "M142G_ABORT governor is not userspace"; exit 1; }
[ "$(cat "$gate")" = 0 ] || { log "M142G_ABORT armed_mask is not 0"; exit 1; }
dmesg | grep -a -E 'exynos-acpm-protocol.*(plugin|Timeout|A50ACPM plugin\[)' | sed 's/^/    /' | tee -a "$out"
att=$(dmesg | grep -a -c "plugin 2 'exynos9610_acpm_fvp.fw' loaded at 0x9000 (5120 bytes), attach 0, is_attached=1")
log "M142G_FVP attached_lines=$att"
[ "$att" = 1 ] || { log "M142G_ABORT FVP plugin not attached; nothing sent"; exit 1; }
b0=$(mhz 0); b4=$(mhz 4)
log "M142G_BOOT_RATE $b0 | $b4"
khz() { printf '%s\n' "$1" | sed -n 's/.* mhz=\([0-9]*\).*/\1/p'; }
down_of() {   # highest level at least 3 % below MHz $2 in policy $1
    t=""; for f in $(tr ' ' '\n' < "$1/scaling_available_frequencies" | sort -n); do [ "$f" -le $(( $2 * 970 )) ] && t=$f; done; echo "$t"; }
near_of() {   # level closest to MHz $2 in policy $1
    best=""; bd=999999999; for f in $(tr ' ' '\n' < "$1/scaling_available_frequencies"); do d=$(( f - $2 * 1000 )); [ $d -lt 0 ] && d=$(( -d )); [ $d -lt $bd ] && { bd=$d; best=$f; }; done; echo "$best"; }
step() {      # policy gatebit cpu target label
    p=$1; bit=$2; cpu=$3; t=$4
    if [ "$(cat "$p/scaling_cur_freq")" = "$t" ]; then
        o=$(tr ' ' '\n' < "$p/scaling_available_frequencies" | grep -v -x "$t" | head -n 1)
        printf '%s\n' "$o" > "$p/scaling_setspeed"; log "M142G_PRESET $5 cache -> $o (not sent)"
    fi
    printf '%s\n' "$bit" > "$gate"
    printf '%s\n' "$t" > "$p/scaling_setspeed"; rc=$?
    printf '0\n' > "$gate"
    sleep 1
    m=$(mhz "$cpu"); got=$(khz "$m")
    dev=$(( got * 1000 - t )); [ $dev -lt 0 ] && dev=$(( -dev ))
    log "M142G_STEP $5 target=${t}kHz rc=$rc measured=${got}MHz gate=$(cat "$gate") | $m"
    dmesg | grep -a 'acpm-clk' | tail -n 1 | sed 's/^/    /' | tee -a "$out"
    [ -n "$got" ] && [ "$dev" -le $(( t * 3 / 100 )) ] || { log "M142G_STOP $5 measured ${got}MHz is not within 3 % of ${t}kHz"; return 1; }
}
m0=$(khz "$b0"); m4=$(khz "$b4")
[ -n "$m0" ] && [ -n "$m4" ] || { log "M142G_ABORT boot rate not measured; nothing sent"; exit 1; }
walk() {      # policy gatebit cpu label bootMHz: boot level -> min (one level at a time) -> max -> boot level
    p=$1; bit=$2; cpu=$3; lab=$4
    boot=$(near_of "$p" "$5")
    asc=$(tr ' ' '\n' < "$p/scaling_available_frequencies" | grep . | sort -n)
    down=$(printf '%s\n' "$asc" | awk -v b="$boot" '$1 < b' | sort -rn)
    up=$(printf '%s\n' "$asc" | sed 1d)       # every level above the minimum, ascending (includes the boot level)
    log "M142G_WALK $lab boot=${boot} down=[$(echo $down)] up=[$(echo $up)] return=${boot}"
    for f in $down $up $boot; do step "$p" "$bit" "$cpu" "$f" "$lab-$f" || return 1; done
}
walk "$p0" 4 0 a53 "$m0" || exit 1
log "M142G_A73_AFTER_A53 $(mhz 4)"
walk "$p4" 8 4 a73 "$m4" || exit 1
log "M142G_A53_AFTER_A73 $(mhz 0)"
log "M142G_SYSTEM online=$(cat /sys/devices/system/cpu/online) state=$(systemctl is-system-running) failed=$(systemctl show -p NFailedUnits --value) acpm_errors=$(dmesg | grep -a -c -i -E 'acpm.*(timeout|timed out|error|fail)') sent=$(dmesg | grep -a -c 'sent to ACPM: 0')"
log "M142G_DONE uptime=$(up)"
