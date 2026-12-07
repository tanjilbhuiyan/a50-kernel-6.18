#!/bin/sh
# M13.6 m13s16: one firmware sleep as m13s14 (WLBT mailbox wake masked, radios as found, no watchdog), woken by an
# INCOMING CALL (INT_MBOX_CP2AP, WAKEUP bit 24, already unmasked): the owner calls the phone ~30 s after SLEEP_NOW.
# Phone comes back => it really slept and wake works (the Power-key path is the gap); stays down => hang in the
# entry or no wake at all. The kernel logs the PSCI return code.
set -eu
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
out=/var/log/m13/m13s16.txt
mkdir -p "${out%/*}"
: > "$out"
log() { printf '%s\n' "$*" | tee -a "$out"; sync; }
up() { cut -d. -f1 /proc/uptime; }
ofono() { m=$(timeout 10 gdbus call --system --dest org.ofono --object-path / --method org.ofono.Manager.GetModems 2>/dev/null | grep -o -E "objectpath '/[a-z_0-9]+'" | head -n 1 | cut -d"'" -f2)
    [ -n "$m" ] || { echo "no-modem"; return; }
    timeout 10 gdbus call --system --dest org.ofono --object-path "$m" --method "org.ofono.$1" 2>/dev/null | grep -o -E "'($2)': <[^<>]*>" | tr '\n' ' '; }
uid=$(id -u phablet)
userctl() { runuser -u phablet -- env XDG_RUNTIME_DIR="/run/user/$uid" systemctl --user "$@"; }
param=/sys/module/exynos9610_sleep/parameters
audio_stopped=0
restore() {
    printf '%s\n' "$old_mask" > "$param/extra_wake_mask" || return 1
    printf '%s\n' "$old_stage" > "$param/stage" || return 1
    if [ "$audio_stopped" = 1 ]; then
        userctl start pulseaudio.socket pulseaudio.service || return 1
    fi
    log "M13S16_RESTORED audio=$(userctl is-active pulseaudio.service)"
}

while [ "$(up)" -lt 120 ]; do sleep 2; done
if ! grep -q '\[deep\]' /sys/power/mem_sleep || ! grep -q '\[none\]' /sys/power/pm_test; then
    log 'M13S16_ABORT unexpected sleep or test mode'
    exit 1
fi
if ! userctl is-active --quiet pulseaudio.service || ! userctl is-active --quiet pulseaudio.socket; then
    log 'M13S16_ABORT audio not ready'
    exit 1
fi
old_mask=$(cat "$param/extra_wake_mask")
old_stage=$(cat "$param/stage")
trap restore EXIT
trap 'exit 1' HUP INT TERM
audio_stopped=1
userctl stop pulseaudio.socket pulseaudio.service
sleep 3
printf '2\n' > "$param/stage"
printf '0x20000\n' > "$param/extra_wake_mask"
log "M13S16_MODEM netreg: $(ofono NetworkRegistration.GetProperties 'Status|Technology|Strength')"
log "M13S16_ARMED uptime=$(up) firmware request in 25 seconds"
sleep 25

before_ok=$(cat /sys/power/suspend_stats/success)
before_fail=$(cat /sys/power/suspend_stats/fail)
log "M13S16_SLEEP_NOW uptime=$(up) (owner: call this phone about 30 s after this line)"
start=$(date +%s)
rc=0
printf 'mem\n' > /sys/power/state || rc=$?
elapsed=$(( $(date +%s) - start ))
after_ok=$(cat /sys/power/suspend_stats/success)
after_fail=$(cat /sys/power/suspend_stats/fail)
log "M13S16_RESUMED rc=$rc wall=${elapsed}s success=$before_ok->$after_ok fail=$before_fail->$after_fail"
dmesg | grep -a -E 'PM: (suspend (entry|exit)|Timekeeping suspended|pm_system_irq_wakeup)|exynos9610-sleep: (checkpoint|entering|woke|early|wakeup source|PSCI)' \
    | tail -25 | tee -a "$out"
log "M13S16_AFTER online=$(cat /sys/devices/system/cpu/online) state=$(systemctl is-system-running) userdata=$(findmnt -no OPTIONS /userdata | cut -d, -f1)"
restore
trap - EXIT
log "M13S16_CALLS $(ofono VoiceCallManager.GetCalls 'State')"
log 'M13S16_DONE'
