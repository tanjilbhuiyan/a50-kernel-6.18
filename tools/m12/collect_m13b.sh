#!/bin/sh
# M13.3: inert boot — the 9610 CPU power-management notifier is registered but no idle state exists in the DT.
# Expected: the driver binds, the PMU regmap is live, "9610 CPU power management registered" appears, and the boot
# behaves exactly like m129r: systemd running, 0 failed units, 0 faults, all subsystems up.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m13b.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops' || true; }
log "M13B_START uptime=$(up) kernel=$(uname -r)"
wait_up 100
log "M13B_PMU $(dmesg | grep -a -c '9610 CPU power management registered') driver_dir=$(ls /sys/bus/platform/drivers/exynos-pmu/ 2>/dev/null | tr '\n' ' ')"
log "M13B_DMESG_PMU"
dmesg | grep -a -i -E 'exynos-pmu|9610 CPU power|cpupm|cpuidle' | tail -8 | sed 's/^/    /' | tee -a "$OUT"
log "M13B_STATE power=$(cat /sys/power/state 2>/dev/null) mem_sleep=$(cat /sys/power/mem_sleep 2>/dev/null) cpuidle=$(ls /sys/devices/system/cpu/cpu0/cpuidle/ 2>/dev/null | tr '\n' ' ')"
log "M13B_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
log "M13B_PROBE frames=%s touch_irq=%s udc=%s wlan=%s bt=%s" \
    "$(sed -n 's/.*scanned=\([0-9]*\).*/\1/p' /sys/devices/platform/148b0000.decon_f/g2b_stats 2>/dev/null)" \
    "$(grep -a -c mip4 /proc/interrupts 2>/dev/null || echo 0)" \
    "$(cat /sys/class/udc/*/state 2>/dev/null | head -1)" \
    "$(cat /sys/class/net/wlan0/operstate 2>/dev/null)" \
    "$(systemctl is-active bluetooth 2>/dev/null)"
sleep 120
log "M13B_AFTER i=$(cat /sys/class/power_supply/battery/current_now 2>/dev/null) cap=$(cat /sys/class/power_supply/battery/capacity 2>/dev/null)"
log "faults=$(faults)"
log "M13B_DONE uptime=$(up)"
