#!/bin/sh
# M13.5 step 1: read-only PMU register dump. Prints the boot-time per-core config and cluster sequencer values
# (before/after the "cpu on" writes) to establish the hardware baseline; no power state is declared or entered.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m13d.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
log "M13D_START uptime=$(up) kernel=$(uname -r)"
wait_up 100
log "M13D_DUMP"
dmesg | grep -a "pmu-dump" | sed 's/^/    /' | tee -a "$OUT"
log "M13D_STATE cpuidle=$(ls /sys/devices/system/cpu/cpu0/cpuidle/ 2>/dev/null | tr '\n' ' ') driver=$(cat /sys/devices/system/cpu/cpuidle/current_driver 2>/dev/null)"
log "M13D_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
log "M13D_PROBE frames=%s touch_irq=%s udc=%s" \
    "$(sed -n 's/.*scanned=\([0-9]*\).*/\1/p' /sys/devices/platform/148b0000.decon_f/g2b_stats 2>/dev/null)" \
    "$(grep -a -c mip4 /proc/interrupts 2>/dev/null || echo 0)" \
    "$(cat /sys/class/udc/*/state 2>/dev/null | head -1)"
log "faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops')"
log "M13D_DONE uptime=$(up)"
