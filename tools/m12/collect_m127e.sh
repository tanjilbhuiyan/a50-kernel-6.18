#!/bin/sh
# M12.7 E: slice 3 — the stock c2 idle state on the boot cluster (cpus 0-3) only. The cpupm mode for
# that cluster is disabled, so the exercised path is the per-CPU firmware C2 (PSCI CPU_SUSPEND state 1).
# Checks: cpuidle state1 exists and its usage/time grow; cpus 4-7 still only have WFI; no faults; boot ok.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m12; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m127e.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops' || true; }
cidle() { cat /sys/devices/system/cpu/cpu$1/cpuidle/state$2/$3 2>/dev/null; }
snap() { printf 'T=%s i=%s c0_use=%s c0_time=%s c1_use=%s c1_time=%s\n' "$(up)" \
    "$(cat /sys/class/power_supply/battery/current_now 2>/dev/null)" \
    "$(cidle 0 0 usage)" "$(cidle 0 0 time)" "$(cidle 0 1 usage)" "$(cidle 0 1 time)"; }
log "M127E_START uptime=$(up) kernel=$(uname -r)"
wait_up 100
log "M127E_CPUPM $(for f in /sys/power/cpupm/*; do echo -n "$(basename $f)=$(cat $f 2>/dev/null) "; done)"
log "M127E_CPUIDLE cpu0=$(ls /sys/devices/system/cpu/cpu0/cpuidle/ 2>/dev/null | tr '\n' ' ') cpu4=$(ls /sys/devices/system/cpu/cpu4/cpuidle/ 2>/dev/null | tr '\n' ' ')"
for i in 0 1; do log "    cpu0 state$i name=$(cidle 0 $i name) usage=$(cidle 0 $i usage) time=$(cidle 0 $i time)"; done
log "M127E_DMESG"
dmesg | grep -a -i -E 'cpupm|cpuidle|idle state|exynos.*idle' | tail -8 | sed 's/^/    /' | tee -a "$OUT"
log "M127E_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
log "M127E_WINDOW (screen on, idle)"
end=$(( $(up) + 60 )); while [ "$(up)" -lt $end ]; do snap; sleep 10; done
log "M127E_WINDOW2 (2 more minutes)"
end=$(( $(up) + 120 )); while [ "$(up)" -lt $end ]; do snap; sleep 15; done
log "M127E_END"
for i in 0 1; do log "    cpu0 state$i name=$(cidle 0 $i name) usage=$(cidle 0 $i usage) time=$(cidle 0 $i time)"; done
log "M127E_PROBE touch_irq=%s frames=%s udc=%s wlan=%s" \
    "$(grep -a -c mip4 /proc/interrupts 2>/dev/null || echo 0)" \
    "$(sed -n 's/.*scanned=\([0-9]*\).*/\1/p' /sys/devices/platform/148b0000.decon_f/g2b_stats 2>/dev/null)" \
    "$(cat /sys/class/udc/*/state 2>/dev/null | head -1)" \
    "$(cat /sys/class/net/wlan0/operstate 2>/dev/null)"
log "faults=$(faults)"
log "M127E_DONE uptime=$(up)"
