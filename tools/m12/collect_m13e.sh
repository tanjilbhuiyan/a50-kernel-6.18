#!/bin/sh
# M13.5 step 2: guarded single-core PMU write/restore (cpu7), no idle state declared.
# Success: pmu-write-test orig=0x8000000f after_off=0x80000000 restored=0x8000000f (ok), boot otherwise unchanged.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m13e.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
log "M13E_START uptime=$(up) kernel=$(uname -r)"
wait_up 100
log "M13E_WRITE_TEST"
dmesg | grep -a "pmu-write-test" | sed 's/^/    /' | tee -a "$OUT"
log "M13E_DUMP_AFTER"
dmesg | grep -a "pmu-dump after" | sed 's/^/    /' | tee -a "$OUT"
log "M13E_STATE cpuidle=$(ls /sys/devices/system/cpu/cpu0/cpuidle/ 2>/dev/null | tr '\n' ' ')"
log "M13E_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l) online=$(cat /sys/devices/system/cpu/online)"
log "M13E_PROBE frames=%s touch_irq=%s udc=%s" \
    "$(sed -n 's/.*scanned=\([0-9]*\).*/\1/p' /sys/devices/platform/148b0000.decon_f/g2b_stats 2>/dev/null)" \
    "$(grep -a -c mip4 /proc/interrupts 2>/dev/null || echo 0)" \
    "$(cat /sys/class/udc/*/state 2>/dev/null | head -1)"
sleep 60
log "M13E_AFTER1MIN i=$(cat /sys/class/power_supply/battery/current_now 2>/dev/null)"
log "faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops')"
log "M13E_DONE uptime=$(up)"
