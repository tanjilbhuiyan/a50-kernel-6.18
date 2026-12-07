#!/bin/sh
# M13.6 deep suspend (m13s10 = m13s9 CPU_OFF MPIDR fix + stock central SoC/MIF sequencer IRQ options 0x8204/0x8210/
# 0x8224/0x8230). Stages: A pm_test=processors (CPU_OFF affinity check), B2 core/stage 2 (prints the A50SLP dump), then
# C real "mem" with the USB cable connected (as the stock trace): the firmware should return at once on a pending
# wake or after the OWNER presses the power key ~20 s after M13S10_SLEEP_NOW. Output synced to /var/log/m13/m13s10.txt.
#
#
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m13s10.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; sync; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops|rcu.*(stall|detected)|Hibern8|UIC.*timed? ?out' || true; }
state() { systemctl show -p SystemState --value; }
uid=$(id -u phablet)
userctl() { runuser -u phablet -- env XDG_RUNTIME_DIR="/run/user/$uid" systemctl --user "$@"; }
audio_stopped=0
restore() {
    printf 'none\n' > /sys/power/pm_test 2>/dev/null
    [ "$audio_stopped" -eq 1 ] && userctl start pulseaudio.socket pulseaudio.service
    log "M13S10_RESTORED audio=$(userctl is-active pulseaudio.service 2>/dev/null) pm_test=$(cat /sys/power/pm_test)"
}

log "M13S10_START uptime=$(up) kernel=$(uname -r)"
wait_up 120
log "M13S10_STATE state=[$(cat /sys/power/state)] mem_sleep=[$(cat /sys/power/mem_sleep)] pm_test=[$(cat /sys/power/pm_test)]"
log "M13S10_DRIVER $(dmesg | grep -a 'exynos9610-sleep' | tail -n 1)"
log "M13S10_SYSTEM state=$(state) failed=$(systemctl show -p NFailedUnits --value) online=$(cat /sys/devices/system/cpu/online)"
grep -q '\[deep\]' /sys/power/mem_sleep || { log "M13S10_ABORT deep not selected"; exit 1; }
f0=$(faults)
trap restore EXIT
trap 'exit 1' HUP INT TERM
audio_stopped=1
userctl stop pulseaudio.socket pulseaudio.service
sleep 3
log "M13S10_AUDIO pulseaudio=$(userctl is-active pulseaudio.service 2>/dev/null)"

stage() {
    level=$1
    printf '%s\n' "$level" > /sys/power/pm_test
    t0=$(up)
    printf 'mem\n' > /sys/power/state; rc=$?
    printf 'none\n' > /sys/power/pm_test
    f=$(faults); on=$(cat /sys/devices/system/cpu/online)
    log "M13S10_STAGE level=$level rc=$rc took=$(( $(up) - t0 ))s online=$on faults=$f state=$(state)"
    dmesg | grep -a -E 'PM: |exynos9610-sleep: (woke|early|entering|wakeup)|Disabling non-boot|Enabling non-boot|psci' \
        | tail -n 12 | sed 's/^/    /' | tee -a "$OUT"; sync
    [ "$rc" -eq 0 ] && [ "$on" = "0-7" ] && [ "$f" -eq "$f0" ]
}

P=/sys/module/exynos9610_sleep/parameters/stage
[ -w "$P" ] || { log "M13S10_ABORT no stage parameter"; exit 1; }
log "M13S10_A processors"
stage processors || { log "M13S10_STOP after A"; exit 1; }
dmesg | grep -a -E 'A50SLP cpu_off|pmu-lpm central-seq' | tail -n 11 | sed 's/^/    /' | tee -a "$OUT"; sync
printf '2\n' > "$P"; log "M13S10_B2 stage=$(cat "$P")"
stage core || { log "M13S10_STOP after B2"; exit 1; }

dmesg | grep -a 'A50SLP' > /var/log/m13/m13s10-a50slp.txt; sync
log "M13S10_SLEEP_NOW uptime=$(up) (owner: press the power key about 20 s after this line)"
sleep 15
before_ok=$(cat /sys/power/suspend_stats/success); before_fail=$(cat /sys/power/suspend_stats/fail)
t0=$(date +%s)
printf 'mem\n' > /sys/power/state; rc=$?
log "M13S10_RESUMED rc=$rc wall=$(( $(date +%s) - t0 ))s uptime=$(up) success=$before_ok->$(cat /sys/power/suspend_stats/success) fail=$before_fail->$(cat /sys/power/suspend_stats/fail) last_failed=$(cat /sys/power/suspend_stats/last_failed_dev 2>/dev/null)"
dmesg | grep -a -E 'PM: |exynos9610-sleep|wakeup source|Disabling non-boot|Enabling non-boot|CPU[0-9]+ is up|Freezing|Restarting' \
    | tail -n 30 | sed 's/^/    /' | tee -a "$OUT"; sync
sleep 5
log "M13S10_AFTER online=$(cat /sys/devices/system/cpu/online) state=$(state) failed=$(systemctl show -p NFailedUnits --value) faults=$(faults) userdata=$(findmnt -no OPTIONS /userdata | cut -d, -f1) udc=$(cat /sys/class/udc/*/state 2>/dev/null | head -n 1) touch_irq=$(grep -a -c mip4 /proc/interrupts)"
log "M13S10_DONE uptime=$(up)"
