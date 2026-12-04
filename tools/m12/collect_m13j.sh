#!/bin/sh
# M13.5 step 7 (m13j = m13j + the stock CPU LPM-init PMU option writes): cpuidle-psci drives c2 (PSCI 0x10000) on cpus 0-3,
# the 9610 PMU notifier writes the per-core config, and the tick is handed to the arm64 hrtimer broadcast while a core
# is in c2. Success: c2 usage/time grow on cpus 0-3 (one CPU may stay shallow as the broadcast owner), rejected flat,
# no faults, the 420 s dump fires. Output persisted in /var/log/m13/M13J.txt.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/M13J.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
cidle() { cat /sys/devices/system/cpu/cpu$1/cpuidle/state$2/$3 2>/dev/null; }
c2() { for c in 0 1 2 3; do printf ' c%s=%s/%s/%s' "$c" "$(cidle $c 1 usage)" "$(cidle $c 1 time)" "$(cidle $c 1 rejected)"; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops|rcu.*(stall|detected)' || true; }
log "M13J_START uptime=$(up) kernel=$(uname -r)"
wait_up 90
log "M13J_DRIVER current=$(cat /sys/devices/system/cpu/cpuidle/current_driver 2>/dev/null) gov=$(cat /sys/devices/system/cpu/cpuidle/current_governor 2>/dev/null)"
for c in 0 4; do log "M13J_STATES cpu$c: $(ls /sys/devices/system/cpu/cpu$c/cpuidle/ 2>/dev/null | tr '\n' ' ')"; done
log "M13J_STATE1 name=$(cidle 0 1 name) desc=$(cidle 0 1 desc) latency=$(cidle 0 1 latency) residency=$(cidle 0 1 residency)"
log "M13J_TICK broadcast=$(grep -a -m1 -E '^Tick Device: mode' /proc/timer_list 2>/dev/null) bc_dev=$(grep -a -A2 'Broadcast device' /proc/timer_list 2>/dev/null | grep -a -m1 'Clock Event Device' | tr -s ' ')"
log "M13J_PMU registered=$(dmesg | grep -a -c "9610 CPU power management registered")"
dmesg | grep -a "pmu-lpm" | sed "s/^/    /" | tee -a "$OUT"
log "M13J_WINDOW (usage/time_us/rejected for c2 on cpus 0-3)"
end=$(( $(up) + 150 )); while [ "$(up)" -lt $end ]; do log "T=$(up)$(c2) faults=$(faults)"; sleep 10; done
log "M13J_SYSTEM state=$(systemctl show -p SystemState --value) failed=$(systemctl show -p NFailedUnits --value)"
log "M13J_PROBE udc=$(cat /sys/class/udc/*/state 2>/dev/null | head -1) touch_irq=$(grep -a -c mip4 /proc/interrupts 2>/dev/null) wlan=$(cat /sys/class/net/wlan0/operstate 2>/dev/null)"
log "M13J_RESULT$(c2) faults=$(faults)"
log "M13J_DONE uptime=$(up)"
