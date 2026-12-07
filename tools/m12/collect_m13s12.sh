#!/bin/sh
# M13.6 long sleep (m13s12 = m13s10 + optional extra WAKEUP_MASK bits). m13s10/s11: the firmware call returned at once on
# a pending INT_MBOX_WLBT2AP even with the radios blocked. Here the collector also sets extra_wake_mask=0x20000 (mask only
# WAKEUP_MASK bit 17) before the real sleep; the phone should stay asleep until the OWNER presses the power key ~20 s
# after M13S12_SLEEP_NOW. Stages A, B2, C (cable connected). Mask and rfkill restored on exit. Output /var/log/m13/m13s12.txt.
#
#
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m13s12.txt; : > "$OUT" 2>/dev/null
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
    printf '0\n' > /sys/module/exynos9610_sleep/parameters/extra_wake_mask 2>/dev/null
    rfkill unblock wlan; rfkill unblock bluetooth
    log "M13S12_RESTORED audio=$(userctl is-active pulseaudio.service 2>/dev/null) pm_test=$(cat /sys/power/pm_test)"
}

log "M13S12_START uptime=$(up) kernel=$(uname -r)"
wait_up 120
log "M13S12_STATE state=[$(cat /sys/power/state)] mem_sleep=[$(cat /sys/power/mem_sleep)] pm_test=[$(cat /sys/power/pm_test)]"
log "M13S12_DRIVER $(dmesg | grep -a 'exynos9610-sleep' | tail -n 1)"
log "M13S12_SYSTEM state=$(state) failed=$(systemctl show -p NFailedUnits --value) online=$(cat /sys/devices/system/cpu/online)"
grep -q '\[deep\]' /sys/power/mem_sleep || { log "M13S12_ABORT deep not selected"; exit 1; }
f0=$(faults)
trap restore EXIT
trap 'exit 1' HUP INT TERM
audio_stopped=1
userctl stop pulseaudio.socket pulseaudio.service
sleep 3
log "M13S12_AUDIO pulseaudio=$(userctl is-active pulseaudio.service 2>/dev/null)"

stage() {
    level=$1
    printf '%s\n' "$level" > /sys/power/pm_test
    t0=$(up)
    printf 'mem\n' > /sys/power/state; rc=$?
    printf 'none\n' > /sys/power/pm_test
    f=$(faults); on=$(cat /sys/devices/system/cpu/online)
    log "M13S12_STAGE level=$level rc=$rc took=$(( $(up) - t0 ))s online=$on faults=$f state=$(state)"
    dmesg | grep -a -E 'PM: |exynos9610-sleep: (woke|early|entering|wakeup)|Disabling non-boot|Enabling non-boot|psci' \
        | tail -n 12 | sed 's/^/    /' | tee -a "$OUT"; sync
    [ "$rc" -eq 0 ] && [ "$on" = "0-7" ] && [ "$f" -eq "$f0" ]
}

P=/sys/module/exynos9610_sleep/parameters/stage
[ -w "$P" ] || { log "M13S12_ABORT no stage parameter"; exit 1; }
log "M13S12_A processors"
stage processors || { log "M13S12_STOP after A"; exit 1; }
dmesg | grep -a -E 'A50SLP cpu_off|pmu-lpm central-seq' | tail -n 11 | sed 's/^/    /' | tee -a "$OUT"; sync
printf '2\n' > "$P"; log "M13S12_B2 stage=$(cat "$P")"
stage core || { log "M13S12_STOP after B2"; exit 1; }

dmesg | grep -a 'A50SLP' > /var/log/m13/m13s12-a50slp.txt; sync
rfkill block wlan; rfkill block bluetooth; sleep 5
printf '0x20000\n' > /sys/module/exynos9610_sleep/parameters/extra_wake_mask
log "M13S12_MASK extra_wake_mask=$(cat /sys/module/exynos9610_sleep/parameters/extra_wake_mask)"
log "M13S12_RADIOS $(rfkill list 2>/dev/null | tr '\n' ' ' | sed 's/  */ /g' | cut -c1-200)"
log "M13S12_SLEEP_NOW uptime=$(up) (owner: press the power key about 20 s after this line)"
sleep 15
before_ok=$(cat /sys/power/suspend_stats/success); before_fail=$(cat /sys/power/suspend_stats/fail)
t0=$(date +%s)
printf 'mem\n' > /sys/power/state; rc=$?
log "M13S12_RESUMED rc=$rc wall=$(( $(date +%s) - t0 ))s uptime=$(up) success=$before_ok->$(cat /sys/power/suspend_stats/success) fail=$before_fail->$(cat /sys/power/suspend_stats/fail) last_failed=$(cat /sys/power/suspend_stats/last_failed_dev 2>/dev/null)"
dmesg | grep -a -E 'PM: |exynos9610-sleep|wakeup source|Disabling non-boot|Enabling non-boot|CPU[0-9]+ is up|Freezing|Restarting' \
    | tail -n 30 | sed 's/^/    /' | tee -a "$OUT"; sync
sleep 5
log "M13S12_AFTER online=$(cat /sys/devices/system/cpu/online) state=$(state) failed=$(systemctl show -p NFailedUnits --value) faults=$(faults) userdata=$(findmnt -no OPTIONS /userdata | cut -d, -f1) udc=$(cat /sys/class/udc/*/state 2>/dev/null | head -n 1) touch_irq=$(grep -a -c mip4 /proc/interrupts)"
log "M13S12_DONE uptime=$(up)"
