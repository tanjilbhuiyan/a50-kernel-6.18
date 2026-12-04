#!/bin/sh
# M13.5: first real deep-idle test on the mainline route — cpuidle-psci drives the c2 state (arm,psci-suspend-param
# 0x10000) while the 9610 PMU notifier writes the per-core config. Success: state1 usage/time grow, rejected stays
# flat, no faults. A hang is possible: the runner restores stock after a force-reboot.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m13f.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
cidle() { cat /sys/devices/system/cpu/cpu$1/cpuidle/state$2/$3 2>/dev/null; }
snap() { printf 'T=%s i=%s u1=%s r1=%s t1=%s u0=%s\n' "$(up)" \
    "$(cat /sys/class/power_supply/battery/current_now 2>/dev/null)" \
    "$(cidle 0 1 usage)" "$(cidle 0 1 rejected)" "$(cidle 0 1 time)" "$(cidle 0 0 usage)"; }
log "M13C_START uptime=$(up) kernel=$(uname -r)"
wait_up 90
log "M13C_DRIVER current=$(cat /sys/devices/system/cpu/cpuidle/current_driver 2>/dev/null) gov=$(cat /sys/devices/system/cpu/cpuidle/current_governor 2>/dev/null)"
log "M13C_STATES cpu0=$(ls /sys/devices/system/cpu/cpu0/cpuidle/ 2>/dev/null | tr '\n' ' ')"
for i in 0 1; do log "    cpu0 state$i name=$(cidle 0 $i name) usage=$(cidle 0 $i usage) rejected=$(cidle 0 $i rejected) time=$(cidle 0 $i time)"; done
log "M13C_PMU $(dmesg | grep -a -c '9610 CPU power management registered')"
log "M13C_WINDOW"
end=$(( $(up) + 120 )); while [ "$(up)" -lt $end ]; do snap; sleep 10; done
log "M13C_END"
for i in 0 1; do log "    cpu0 state$i name=$(cidle 0 $i name) usage=$(cidle 0 $i usage) rejected=$(cidle 0 $i rejected) time=$(cidle 0 $i time)"; done
log "M13C_PROBE frames=%s touch_irq=%s udc=%s wlan=%s" \
    "$(sed -n 's/.*scanned=\([0-9]*\).*/\1/p' /sys/devices/platform/148b0000.decon_f/g2b_stats 2>/dev/null)" \
    "$(grep -a -c mip4 /proc/interrupts 2>/dev/null || echo 0)" \
    "$(cat /sys/class/udc/*/state 2>/dev/null | head -1)" \
    "$(cat /sys/class/net/wlan0/operstate 2>/dev/null)"
log "faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops')"
log "M13C_DONE uptime=$(up)"
