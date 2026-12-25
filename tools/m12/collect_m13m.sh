#!/bin/sh
# M13.5 m13m (tasks/M13.5-deep-idle.md): m13l (c2 on all eight CPUs through cpuidle-psci, PSCI 0x10000, the 9610 PMU
# notifier, the MCT broadcast device mct-comp) + NO_HZ_IDLE, so the menu governor runs. Measures c2 usage/time/
# rejected on cpus 0-7, the MCT IRQs per CPU, faults, and the timed dump. Output persisted in /var/log/m13/M13M.txt.
# Review M13-R3: MCT selectors are anchored (IRQ name starting with mct; dmesg "mct" not preceded by a letter, so
# "systemctl" no longer counts) and IRQ counts stay per CPU (NAME=cpu0/.../cpuN).
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/M13M.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
cidle() { cat /sys/devices/system/cpu/cpu$1/cpuidle/state$2/$3 2>/dev/null; }
c2() { for c in 0 1 2 3 4 5 6 7; do printf ' c%s=%s/%s/%s' "$c" "$(cidle $c 1 usage)" "$(cidle $c 1 time)" "$(cidle $c 1 rejected)"; done; }
mct_irqs() { awk 'NR==1 { nc=NF; next } $NF ~ /^mct/ { o=""; for (i=2; i<=nc+1; i++) o=o (i>2 ? "/" : "") $i; printf "%s=%s ", $NF, o }' /proc/interrupts; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops|rcu.*(stall|detected)' || true; }
log "M13M_START uptime=$(up) kernel=$(uname -r)"
wait_up 90
log "M13M_DRIVER current=$(cat /sys/devices/system/cpu/cpuidle/current_driver 2>/dev/null) gov=$(cat /sys/devices/system/cpu/cpuidle/current_governor 2>/dev/null)"
for c in 0 4; do log "M13M_STATES cpu$c: $(ls /sys/devices/system/cpu/cpu$c/cpuidle/ 2>/dev/null | tr '\n' ' ')"; done
log "M13M_STATE1 name=$(cidle 0 1 name) desc=$(cidle 0 1 desc) latency=$(cidle 0 1 latency) residency=$(cidle 0 1 residency)"
log "M13M_TICK broadcast=$(grep -a -m1 -E '^Tick Device: mode' /proc/timer_list 2>/dev/null) bc_dev=$(grep -a -A2 'Broadcast device' /proc/timer_list 2>/dev/null | grep -a -m1 'Clock Event Device' | tr -s ' ')"
log "M13M_MCT clocksource=$(cat /sys/devices/system/clocksource/clocksource0/current_clocksource 2>/dev/null) irqs=$(mct_irqs) dmesg=$(dmesg | grep -a -i -c -E '(^|[^a-z])mct')"
log "M13M_PMU registered=$(dmesg | grep -a -c "9610 CPU power management registered")"
dmesg | grep -a -E "pmu-dump after reg\[0x24|CMU_CPUCL1" | sed "s/^/    /" | tee -a "$OUT"
log "M13M_WINDOW (usage/time_us/rejected for c2 on cpus 0-7)"
end=$(( $(up) + 150 )); while [ "$(up)" -lt $end ]; do log "T=$(up)$(c2) faults=$(faults)"; sleep 10; done
log "M13M_SYSTEM state=$(systemctl show -p SystemState --value) failed=$(systemctl show -p NFailedUnits --value)"
log "M13M_PROBE udc=$(cat /sys/class/udc/*/state 2>/dev/null | head -1) touch_irq=$(grep -a -c mip4 /proc/interrupts 2>/dev/null) wlan=$(cat /sys/class/net/wlan0/operstate 2>/dev/null)"
log "M13M_MCT_END clocksource=$(cat /sys/devices/system/clocksource/clocksource0/current_clocksource 2>/dev/null) irqs=$(mct_irqs) dmesg=$(dmesg | grep -a -i -c -E '(^|[^a-z])mct')"
log "M13M_RESULT$(c2) faults=$(faults)"
log "M13M_DONE uptime=$(up)"
