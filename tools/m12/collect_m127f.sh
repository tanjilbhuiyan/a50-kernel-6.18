#!/bin/sh
# M12.7 F: diagnostics only (same images as m127e). Why do the DT-state CPUs (0-3) not use cpuidle while
# the WFI-only cpu4 does? Dumps the per-device driver binding, the sibling masks, every state attribute and the
# full cpuidle/DT-idle log lines once. No writes to kernel interfaces.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m12; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m127f.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
log "M127F_START uptime=$(up) kernel=$(uname -r)"
wait_up 100
log "M127F_DRIVERS"
for c in 0 1 2 3 4 5 6 7; do
    log "  cpu$c driver=$(cat /sys/devices/system/cpu/cpu$c/cpuidle/driver/name 2>/dev/null) states=$(ls /sys/devices/system/cpu/cpu$c/cpuidle/ 2>/dev/null | grep -c '^state[0-9]') siblings=$(cat /sys/devices/system/cpu/cpu$c/topology/thread_siblings_list 2>/dev/null)"
done
log "M127F_GLOBAL driver=$(cat /sys/devices/system/cpu/cpuidle/current_driver 2>/dev/null) gov=$(cat /sys/devices/system/cpu/cpuidle/current_governor 2>/dev/null) govs=$(cat /sys/devices/system/cpu/cpuidle/available_governors 2>/dev/null)"
log "M127F_STATE1_FILES $(ls /sys/devices/system/cpu/cpu0/cpuidle/state1/ 2>/dev/null | tr '\n' ' ')"
for f in /sys/devices/system/cpu/cpu0/cpuidle/state1/*; do log "    $(basename $f)=$(cat "$f" 2>/dev/null)"; done
log "M127F_STATE0_FILES $(ls /sys/devices/system/cpu/cpu0/cpuidle/state0/ 2>/dev/null | tr '\n' ' ')"
log "M127F_DMESG_CPUIDLE"
dmesg | grep -a -i -E 'cpuidle|idle-state|DT idle|cpupm|ladder|menu' | sed 's/^/    /' | tee -a "$OUT"
log "M127F_CPUPM $(for f in /sys/power/cpupm/*; do echo -n "$(basename $f)=$(cat $f 2>/dev/null) "; done)"
log "M127F_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
log "M127F_IDLE i=$(cat /sys/class/power_supply/battery/current_now 2>/dev/null)"
log "faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops' || true)"
log "M127F_DONE uptime=$(up)"
