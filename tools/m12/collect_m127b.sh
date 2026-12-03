#!/bin/sh
# M12.7 B: idle states (CONFIG_CPU_IDLE + ARM_PSCI_CPUIDLE + the stock C2 state 0x10000). Read-only from userspace.
#  * inventory: /sys/devices/system/cpu/cpu*/cpuidle/state*/{name,usage,time} + the cpuidle/psci init lines;
#  * screen-on window 60 s, then the owner turns the screen off (power key) for 120 s, then back on for 60 s;
#  * every 10 s: battery current/capacity/status and the per-cluster idle time deltas -> C2 must be entered (usage>0)
#    and the screen-off window must draw less current than the screen-on one;
#  * faults + a post-window probe (touch IRQ, frames, udc, wlan).
# Everything is tee'd to /var/log/m12/m127b.txt (persistent) as well.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m12; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m127b.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops' || true; }
p() { cat "/sys/class/power_supply/$1/$2" 2>/dev/null; }
cidle() { cat /sys/devices/system/cpu/cpu$1/cpuidle/state$2/$3 2>/dev/null; }
snap() {
    printf 'T=%s i=%s cap=%s st=%s t=%s c0_use=%s c0_time=%s c7_use=%s c7_time=%s\n' "$(up)" \
        "$(p battery current_now)" "$(p battery capacity)" "$(p battery status)" "$(p battery temp)" \
        "$(cidle 0 1 usage)" "$(cidle 0 1 time)" "$(cidle 7 1 usage)" "$(cidle 7 1 time)"
}
log "M127B_START uptime=$(up) kernel=$(uname -r)"
wait_up 90
log "M127B_CPUIDLE states=$(ls /sys/devices/system/cpu/cpu0/cpuidle/ 2>/dev/null | tr '\n' ' ')"
for i in 0 1 2; do log "    cpu0 state$i name=$(cidle 0 $i name) usage=$(cidle 0 $i usage) time=$(cidle 0 $i time)"; done
log "M127B_DRIVER"
dmesg | grep -a -i -E 'cpuidle|psci|idle state|DT idle' | tail -8 | sed 's/^/    /' | tee -a "$OUT" >/dev/null
log "M127B_SCREEN_ON_WINDOW"
end=$(( $(up) + 60 )); while [ "$(up)" -lt $end ]; do snap; sleep 10; done
log "M127B_SCREEN_OFF owner: press the power key to switch the screen off"
wait_up $(( $(up) + 20 ))
log "M127B_SCREEN_OFF_WINDOW"
end=$(( $(up) + 120 )); while [ "$(up)" -lt $end ]; do snap; sleep 10; done
log "M127B_SCREEN_ON owner: press the power key to switch the screen back on"
wait_up $(( $(up) + 15 ))
log "M127B_SCREEN_ON_WINDOW2"
end=$(( $(up) + 60 )); while [ "$(up)" -lt $end ]; do snap; sleep 10; done
log "M127B_END"
snap
printf 'PROBE touch_irq=%s frames=%s udc=%s wlan=%s\n' \
    "$(grep -a -c mip4 /proc/interrupts 2>/dev/null || echo 0)" \
    "$(sed -n 's/.*scanned=\([0-9]*\).*/\1/p' /sys/devices/platform/148b0000.decon_f/g2b_stats 2>/dev/null)" \
    "$(cat /sys/class/udc/*/state 2>/dev/null | head -1)" \
    "$(cat /sys/class/net/wlan0/operstate 2>/dev/null)" | tee -a "$OUT"
log "faults=$(faults)"
log "M127B_DONE uptime=$(up)"
