#!/bin/sh
# M12.7 C: the cpupm + exynos64 cpuidle port linked in, with NO DT cpupm node yet (inert slice 1).
# Expected: normal boot, no cpuidle states registered (the driver finds no exynos,idle-state), no cpupm sysfs,
# zero faults, all services up. This proves the port does not disturb a normal boot.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m12; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m127c.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops' || true; }
log "M127C_START uptime=$(up) kernel=$(uname -r)"
wait_up 110
log "M127C_CPUIDLE dir=$(ls -d /sys/devices/system/cpu/cpu0/cpuidle 2>/dev/null || echo absent)"
log "M127C_CPUPM_SYSFS $(ls /sys/devices/system/cpupm 2>/dev/null | tr '\n' ' ' || echo absent)"
log "M127C_DMESG"
dmesg | grep -a -i -E 'cpupm|cpuidle|exynos.*idle|psci' | tail -10 | sed 's/^/    /' | tee -a "$OUT" >/dev/null
log "M127C_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
log "M127C_PROBE touch_irq=%s frames=%s udc=%s wlan=%s" \
    "$(grep -a -c mip4 /proc/interrupts 2>/dev/null || echo 0)" \
    "$(sed -n 's/.*scanned=\([0-9]*\).*/\1/p' /sys/devices/platform/148b0000.decon_f/g2b_stats 2>/dev/null)" \
    "$(cat /sys/class/udc/*/state 2>/dev/null | head -1)" \
    "$(cat /sys/class/net/wlan0/operstate 2>/dev/null)"
sleep 120
log "M127C_AFTER2MIN $(cut -d' ' -f1 /proc/uptime) i=$(cat /sys/class/power_supply/battery/current_now 2>/dev/null) cap=$(cat /sys/class/power_supply/battery/capacity 2>/dev/null)"
log "faults=$(faults)"
log "M127C_DONE uptime=$(up)"
