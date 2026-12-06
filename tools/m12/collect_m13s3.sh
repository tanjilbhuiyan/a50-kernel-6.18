#!/bin/sh
# M13.6 deep-suspend bisection boot (m13s3 = m13s2 + CL0 watchdog guard: a syscore hang ends in a warm reset that keeps the checkpoint).
# m13s1: pm_test=processors passed, pm_test=core hung in syscore with no log. Gated stages here:
#   B1 stage=1, pm_test=core : wakeup masks + save + restore of the stock register lists only
#   B2 stage=2, pm_test=core : + the stock enter_sleep / earlywkup_sleep PMU sequences (no firmware call)
#   C  stage=2, real "mem"   : PSCI 0x03000000; the OWNER presses the power key ~20 s after M13S3_SLEEP_NOW
# Every step and register block is checkpointed into the DSS log and INFORM3 is set, so after a hang a forced
# reset lands in Download mode and the runner restores stock; the last checkpoint is read on stock.
# PulseAudio is stopped first (ABOX's PM-prepare veto) and restarted on exit. USB SSH drops while asleep, so
# every line is also written (and synced) to /var/log/m13/m13s3.txt.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m13s3.txt; : > "$OUT" 2>/dev/null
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
    log "M13S3_RESTORED audio=$(userctl is-active pulseaudio.service 2>/dev/null) pm_test=$(cat /sys/power/pm_test)"
}

log "M13S3_START uptime=$(up) kernel=$(uname -r)"
wait_up 120
log "M13S3_STATE state=[$(cat /sys/power/state)] mem_sleep=[$(cat /sys/power/mem_sleep)] pm_test=[$(cat /sys/power/pm_test)]"
log "M13S3_DRIVER $(dmesg | grep -a 'exynos9610-sleep' | tail -n 1)"
log "M13S3_SYSTEM state=$(state) failed=$(systemctl show -p NFailedUnits --value) online=$(cat /sys/devices/system/cpu/online)"
grep -q '\[deep\]' /sys/power/mem_sleep || { log "M13S3_ABORT deep not selected"; exit 1; }
f0=$(faults)
trap restore EXIT
trap 'exit 1' HUP INT TERM
audio_stopped=1
userctl stop pulseaudio.socket pulseaudio.service
sleep 3
log "M13S3_AUDIO pulseaudio=$(userctl is-active pulseaudio.service 2>/dev/null)"

stage() {
    level=$1
    printf '%s\n' "$level" > /sys/power/pm_test
    t0=$(up)
    printf 'mem\n' > /sys/power/state; rc=$?
    printf 'none\n' > /sys/power/pm_test
    f=$(faults); on=$(cat /sys/devices/system/cpu/online)
    log "M13S3_STAGE level=$level rc=$rc took=$(( $(up) - t0 ))s online=$on faults=$f state=$(state)"
    dmesg | grep -a -E 'PM: |exynos9610-sleep: (woke|early|entering|wakeup)|Disabling non-boot|Enabling non-boot|psci' \
        | tail -n 12 | sed 's/^/    /' | tee -a "$OUT"; sync
    [ "$rc" -eq 0 ] && [ "$on" = "0-7" ] && [ "$f" -eq "$f0" ]
}

P=/sys/module/exynos9610_sleep/parameters/stage
[ -w "$P" ] || { log "M13S3_ABORT no stage parameter"; exit 1; }
printf '1\n' > "$P"; log "M13S3_B1 stage=$(cat "$P")"
stage core || { log "M13S3_STOP after B1"; exit 1; }
printf '2\n' > "$P"; log "M13S3_B2 stage=$(cat "$P")"
stage core || { log "M13S3_STOP after B2"; exit 1; }

log "M13S3_SLEEP_NOW uptime=$(up) (owner: press the power key about 20 s after this line)"
sleep 15
before_ok=$(cat /sys/power/suspend_stats/success); before_fail=$(cat /sys/power/suspend_stats/fail)
t0=$(date +%s)
printf 'mem\n' > /sys/power/state; rc=$?
log "M13S3_RESUMED rc=$rc wall=$(( $(date +%s) - t0 ))s uptime=$(up) success=$before_ok->$(cat /sys/power/suspend_stats/success) fail=$before_fail->$(cat /sys/power/suspend_stats/fail) last_failed=$(cat /sys/power/suspend_stats/last_failed_dev 2>/dev/null)"
dmesg | grep -a -E 'PM: |exynos9610-sleep|wakeup source|Disabling non-boot|Enabling non-boot|CPU[0-9]+ is up|Freezing|Restarting' \
    | tail -n 30 | sed 's/^/    /' | tee -a "$OUT"; sync
sleep 5
log "M13S3_AFTER online=$(cat /sys/devices/system/cpu/online) state=$(state) failed=$(systemctl show -p NFailedUnits --value) faults=$(faults) userdata=$(findmnt -no OPTIONS /userdata | cut -d, -f1) udc=$(cat /sys/class/udc/*/state 2>/dev/null | head -n 1) touch_irq=$(grep -a -c mip4 /proc/interrupts)"
log "M13S3_DONE uptime=$(up)"
