#!/bin/sh
# M12.7 D: slice 2 — the DT cpupm node is present (two cluster modes) but there are still no
# exynos,idle-state nodes, so the cpuidle driver registers WFI only and nothing can enter a
# power mode. Verifies the DT parse and the sysfs knobs without any C2 risk.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m12; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m127d.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops' || true; }
log "M127D_START uptime=$(up) kernel=$(uname -r)"
wait_up 110
log "M127D_CPUPM_SYSFS"
for f in /sys/devices/system/cpupm/*; do [ -e "$f" ] && log "    $(basename "$f")=$(cat "$f" 2>/dev/null)"; done
log "M127D_CPUIDLE states=$(ls /sys/devices/system/cpu/cpu0/cpuidle/ 2>/dev/null | tr '\n' ' ')"
log "    cpu0 state0 name=$(cat /sys/devices/system/cpu/cpu0/cpuidle/state0/name 2>/dev/null) usage=$(cat /sys/devices/system/cpu/cpu0/cpuidle/state0/usage 2>/dev/null)"
log "M127D_DMESG"
dmesg | grep -a -i -E 'cpupm|cpuidle|exynos.*idle' | tail -8 | sed 's/^/    /' | tee -a "$OUT"
log "M127D_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
sleep 150
log "M127D_IDLE i=$(cat /sys/class/power_supply/battery/current_now 2>/dev/null) cap=$(cat /sys/class/power_supply/battery/capacity 2>/dev/null) c0_usage=$(cat /sys/devices/system/cpu/cpu0/cpuidle/state0/usage 2>/dev/null)"
log "faults=$(faults)"
log "M127D_DONE uptime=$(up)"
