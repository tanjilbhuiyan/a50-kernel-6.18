#!/bin/sh
# M13.6 m13s15: one firmware sleep as m13s14 (WLBT mailbox wake masked, radios as found), with the CL0 watchdog kept
# running across the PSCI call (wdt_through_sleep=1, ~82 s). Self-reset => hung in the entry; staying down => asleep.
set -eu
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
out=/var/log/m13/m13s15.txt
mkdir -p "${out%/*}"
: > "$out"
log() { printf '%s\n' "$*" | tee -a "$out"; sync; }
up() { cut -d. -f1 /proc/uptime; }
uid=$(id -u phablet)
userctl() { runuser -u phablet -- env XDG_RUNTIME_DIR="/run/user/$uid" systemctl --user "$@"; }
param=/sys/module/exynos9610_sleep/parameters
audio_stopped=0
restore() {
    printf '%s\n' "$old_mask" > "$param/extra_wake_mask" || return 1
    printf '%s\n' "$old_stage" > "$param/stage" || return 1
    printf '%s\n' "$old_wdt" > "$param/wdt_through_sleep" || return 1
    if [ "$audio_stopped" = 1 ]; then
        userctl start pulseaudio.socket pulseaudio.service || return 1
    fi
    log "M13S15_RESTORED audio=$(userctl is-active pulseaudio.service)"
}

while [ "$(up)" -lt 120 ]; do sleep 2; done
if ! grep -q '\[deep\]' /sys/power/mem_sleep || ! grep -q '\[none\]' /sys/power/pm_test; then
    log 'M13S15_ABORT unexpected sleep or test mode'
    exit 1
fi
if ! userctl is-active --quiet pulseaudio.service || ! userctl is-active --quiet pulseaudio.socket; then
    log 'M13S15_ABORT audio not ready'
    exit 1
fi
old_mask=$(cat "$param/extra_wake_mask")
old_stage=$(cat "$param/stage")
old_wdt=$(cat "$param/wdt_through_sleep")
trap restore EXIT
trap 'exit 1' HUP INT TERM
audio_stopped=1
userctl stop pulseaudio.socket pulseaudio.service
sleep 3
printf '2\n' > "$param/stage"
printf '0x20000\n' > "$param/extra_wake_mask"
printf '1\n' > "$param/wdt_through_sleep"
log "M13S15_WDT wdt_through_sleep=$(cat "$param/wdt_through_sleep")"
log "M13S15_ARMED uptime=$(up) firmware request in 25 seconds"
sleep 25

before_ok=$(cat /sys/power/suspend_stats/success)
before_fail=$(cat /sys/power/suspend_stats/fail)
log "M13S15_SLEEP_NOW uptime=$(up)"
start=$(date +%s)
rc=0
printf 'mem\n' > /sys/power/state || rc=$?
elapsed=$(( $(date +%s) - start ))
after_ok=$(cat /sys/power/suspend_stats/success)
after_fail=$(cat /sys/power/suspend_stats/fail)
log "M13S15_RESUMED rc=$rc wall=${elapsed}s success=$before_ok->$after_ok fail=$before_fail->$after_fail"
dmesg | grep -a -E 'PM: (suspend (entry|exit)|Timekeeping suspended|pm_system_irq_wakeup)|exynos9610-sleep: (checkpoint|entering|woke|early|wakeup source)' \
    | tail -25 | tee -a "$out"
log "M13S15_AFTER online=$(cat /sys/devices/system/cpu/online) state=$(systemctl is-system-running) userdata=$(findmnt -no OPTIONS /userdata | cut -d, -f1)"
restore
trap - EXIT
log 'M13S15_DONE'
