#!/bin/sh
# M12.7 G: c2 on cpus 0-3 plus the minimal PMUCAL core sequences. Success = state1/usage grows,
# state1/rejected stays flat, time accumulates, no faults, boot stays healthy.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m12; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m127h.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops' || true; }
cidle() { cat /sys/devices/system/cpu/cpu$1/cpuidle/state$2/$3 2>/dev/null; }
snap() { printf 'T=%s i=%s cap=%s st=%s u1=%s r1=%s t1=%s u0=%s\n' "$(up)" \
    "$(cat /sys/class/power_supply/battery/current_now 2>/dev/null)" \
    "$(cat /sys/class/power_supply/battery/capacity 2>/dev/null)" \
    "$(cat /sys/class/power_supply/battery/status 2>/dev/null)" \
    "$(cidle 0 1 usage)" "$(cidle 0 1 rejected)" "$(cidle 0 1 time)" "$(cidle 0 0 usage)"; }
log "M127I_CHARGE_START cap=$(cat /sys/class/power_supply/battery/capacity 2>/dev/null) st=$(cat /sys/class/power_supply/battery/status 2>/dev/null) i=$(cat /sys/class/power_supply/battery/current_now 2>/dev/null) ac=$(cat /sys/class/power_supply/ac/online 2>/dev/null) usb=$(cat /sys/class/power_supply/usb/online 2>/dev/null)"
dmesg | grep -a 'SM5713 charger control\|charging disabled' | tail -3 | sed 's/^/    /' | tee -a "$OUT"
log "M127I_START uptime=$(up) kernel=$(uname -r)"
wait_up 90
log "M127I_STATE driver=$(cat /sys/devices/system/cpu/cpuidle/current_driver 2>/dev/null) gov=$(cat /sys/devices/system/cpu/cpuidle/current_governor 2>/dev/null)"
log "  cpu0 state1: name=$(cidle 0 1 name) usage=$(cidle 0 1 usage) rejected=$(cidle 0 1 rejected) time=$(cidle 0 1 time)"
log "M127I_DMESG"
dmesg | grep -a -i -E 'cpupm|cpuidle|sequencer|PSCI idle|exynos_idle|idle state' | tail -10 | sed 's/^/    /' | tee -a "$OUT"
log "M127I_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
log "M127I_WINDOW"
end=$(( $(up) + 90 )); while [ "$(up)" -lt $end ]; do snap; sleep 10; done
log "M127I_END"
snap
log "  cpu0 state1: usage=$(cidle 0 1 usage) rejected=$(cidle 0 1 rejected) time=$(cidle 0 1 time)"
log "M127I_PROBE touch_irq=%s frames=%s udc=%s wlan=%s" \
    "$(grep -a -c mip4 /proc/interrupts 2>/dev/null || echo 0)" \
    "$(sed -n 's/.*scanned=\([0-9]*\).*/\1/p' /sys/devices/platform/148b0000.decon_f/g2b_stats 2>/dev/null)" \
    "$(cat /sys/class/udc/*/state 2>/dev/null | head -1)" \
    "$(cat /sys/class/net/wlan0/operstate 2>/dev/null)"
log "faults=$(faults)"
log "M127I_DONE uptime=$(up)"
