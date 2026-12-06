#!/bin/sh
# M13.6 first deep-suspend boot (m13s1 = m13ufse base + TEST ONLY exynos9610-sleep, stock SYS_SLEEP replay).
# Three gated stages; a stage runs only if the previous one passed (rc 0, CPUs 0-7 online, no new faults,
# systemd still running):
#   A  pm_test=processors : non-boot CPUs offlined and onlined through PSCI (not covered by the dry runs)
#   B  pm_test=core       : syscore suspend/resume incl. our SYS_SLEEP masks, save, enter, early-wakeup,
#                           restore - everything except the firmware call
#   C  real "mem" (deep)  : PSCI 0x03000000; the OWNER presses the power key ~20 s after M13S1_SLEEP_NOW
# PulseAudio is stopped first (ABOX's PM-prepare veto) and restarted on exit. USB SSH drops while asleep, so
# every line is also written (and synced) to /var/log/m13/m13s1.txt.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m13s1.txt; : > "$OUT" 2>/dev/null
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
    log "M13S1_RESTORED audio=$(userctl is-active pulseaudio.service 2>/dev/null) pm_test=$(cat /sys/power/pm_test)"
}

log "M13S1_START uptime=$(up) kernel=$(uname -r)"
wait_up 120
log "M13S1_STATE state=[$(cat /sys/power/state)] mem_sleep=[$(cat /sys/power/mem_sleep)] pm_test=[$(cat /sys/power/pm_test)]"
log "M13S1_DRIVER $(dmesg | grep -a 'exynos9610-sleep' | tail -n 1)"
log "M13S1_SYSTEM state=$(state) failed=$(systemctl show -p NFailedUnits --value) online=$(cat /sys/devices/system/cpu/online)"
grep -q '\[deep\]' /sys/power/mem_sleep || { log "M13S1_ABORT deep not selected"; exit 1; }
f0=$(faults)
trap restore EXIT
trap 'exit 1' HUP INT TERM
audio_stopped=1
userctl stop pulseaudio.socket pulseaudio.service
sleep 3
log "M13S1_AUDIO pulseaudio=$(userctl is-active pulseaudio.service 2>/dev/null)"

stage() {
    level=$1
    printf '%s\n' "$level" > /sys/power/pm_test
    t0=$(up)
    printf 'mem\n' > /sys/power/state; rc=$?
    printf 'none\n' > /sys/power/pm_test
    f=$(faults); on=$(cat /sys/devices/system/cpu/online)
    log "M13S1_STAGE level=$level rc=$rc took=$(( $(up) - t0 ))s online=$on faults=$f state=$(state)"
    dmesg | grep -a -E 'PM: |exynos9610-sleep|Disabling non-boot|Enabling non-boot|CPU[0-9]+ is up|CPU[0-9]+: shutdown|psci' \
        | tail -n 16 | sed 's/^/    /' | tee -a "$OUT"; sync
    [ "$rc" -eq 0 ] && [ "$on" = "0-7" ] && [ "$f" -eq "$f0" ]
}

stage processors || { log "M13S1_STOP after A"; exit 1; }
stage core || { log "M13S1_STOP after B"; exit 1; }

log "M13S1_SLEEP_NOW uptime=$(up) (owner: press the power key about 20 s after this line)"
sleep 15
before_ok=$(cat /sys/power/suspend_stats/success); before_fail=$(cat /sys/power/suspend_stats/fail)
t0=$(date +%s)
printf 'mem\n' > /sys/power/state; rc=$?
log "M13S1_RESUMED rc=$rc wall=$(( $(date +%s) - t0 ))s uptime=$(up) success=$before_ok->$(cat /sys/power/suspend_stats/success) fail=$before_fail->$(cat /sys/power/suspend_stats/fail) last_failed=$(cat /sys/power/suspend_stats/last_failed_dev 2>/dev/null)"
dmesg | grep -a -E 'PM: |exynos9610-sleep|wakeup source|Disabling non-boot|Enabling non-boot|CPU[0-9]+ is up|Freezing|Restarting' \
    | tail -n 30 | sed 's/^/    /' | tee -a "$OUT"; sync
sleep 5
log "M13S1_AFTER online=$(cat /sys/devices/system/cpu/online) state=$(state) failed=$(systemctl show -p NFailedUnits --value) faults=$(faults) userdata=$(findmnt -no OPTIONS /userdata | cut -d, -f1) udc=$(cat /sys/class/udc/*/state 2>/dev/null | head -n 1) touch_irq=$(grep -a -c mip4 /proc/interrupts)"
log "M13S1_DONE uptime=$(up)"
