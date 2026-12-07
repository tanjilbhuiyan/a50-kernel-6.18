#!/bin/sh
# Compare one unplugged 6.18 SYS_SLEEP cycle with the sustained stock trace.
set -eu
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac

out=/var/log/m13/m13s17.txt
mkdir -p "${out%/*}"
: > "$out"
log() { printf '%s\n' "$*" | tee -a "$out"; sync; }
uptime_s() { cut -d. -f1 /proc/uptime; }
param=/sys/module/exynos9610_sleep/parameters
stats=/sys/power/suspend_stats
uid=$(id -u phablet)
userctl() { runuser -u phablet -- env XDG_RUNTIME_DIR="/run/user/$uid" systemctl --user "$@"; }

while [ "$(uptime_s)" -lt 120 ]; do sleep 2; done
if ! dmesg | grep -q 'stock PMU system low-power options applied'; then
    log 'M13S17_ABORT stock PMU options were not verified at boot'
    exit 1
fi
if ! grep -q '\[deep\]' /sys/power/mem_sleep || ! grep -q '\[none\]' /sys/power/pm_test ||
   [ "$(cat "$param/extra_wake_mask")" != 0 ] || [ "$(cat "$param/wdt_through_sleep")" != N ]; then
    log 'M13S17_ABORT unexpected sleep, wake mask or watchdog setting'
    exit 1
fi
if ! userctl is-active --quiet pulseaudio.service || ! userctl is-active --quiet pulseaudio.socket; then
    log 'M13S17_ABORT audio not ready'
    exit 1
fi

old_stage=$(cat "$param/stage")
restore() {
    stage_rc=0
    printf '%s\n' "$old_stage" > "$param/stage" || stage_rc=$?
    userctl start pulseaudio.socket pulseaudio.service || return 1
    [ "$stage_rc" -eq 0 ]
}
trap restore EXIT
trap 'exit 1' HUP INT TERM
userctl stop pulseaudio.socket pulseaudio.service
sleep 3
printf '2\n' > "$param/stage"
log "M13S17_ARMED uptime=$(uptime_s) firmware request in 45 seconds. Unplug USB and blank the screen."
sleep 45

ac_online=$(cat /sys/class/power_supply/ac/online)
usb_online=$(cat /sys/class/power_supply/usb/online)
if [ "$ac_online" != 0 ] || [ "$usb_online" != 0 ]; then
    log "M13S17_ABORT charger connected: ac=$ac_online usb=$usb_online"
    exit 1
fi
before_ok=$(cat "$stats/success")
before_fail=$(cat "$stats/fail")
log "M13S17_SLEEP_NOW uptime=$(uptime_s) ac=$ac_online usb=$usb_online"
start=$(date +%s)
rc=0
printf 'mem\n' > /sys/power/state || rc=$?
elapsed=$(( $(date +%s) - start ))
after_ok=$(cat "$stats/success")
after_fail=$(cat "$stats/fail")
log "M13S17_RESUMED rc=$rc wall=${elapsed}s success=$before_ok->$after_ok fail=$before_fail->$after_fail"
dmesg | grep -a -E 'A50SLP (enter|cpu_off)|PM: (suspend (entry|exit)|Timekeeping suspended|pm_system_irq_wakeup)|exynos9610-sleep: (checkpoint|entering|woke|early|wakeup source|PSCI)' \
    | tail -100 | tee -a "$out"
log "M13S17_AFTER online=$(cat /sys/devices/system/cpu/online) state=$(systemctl is-system-running) userdata=$(findmnt -no OPTIONS /userdata | cut -d, -f1)"
trap - EXIT
restore || { log 'M13S17_ABORT runtime restore failed'; exit 1; }
log 'M13S17_DONE'
