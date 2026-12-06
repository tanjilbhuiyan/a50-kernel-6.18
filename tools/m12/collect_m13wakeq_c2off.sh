#!/bin/sh
# Quiesce PulseAudio and select the C2 condition for the dry run.
set -eu
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
mode=${M13_C2_MODE:-off}
case "$mode" in on|off|little-off|big-off) ;; *) exit 2 ;; esac
uid=$(id -u phablet)
changed=
audio_stopped=0

userctl() { runuser -u phablet -- env XDG_RUNTIME_DIR="/run/user/$uid" systemctl --user "$@"; }
restore() {
    local_status=0
    printf 'none\n' > /sys/power/pm_test || local_status=1
    for state in $changed; do printf '0\n' > "$state" || local_status=1; done
    if [ "$audio_stopped" -eq 1 ]; then
        userctl start pulseaudio.socket pulseaudio.service || local_status=1
    fi
    printf 'M13WAKE_CONTROL_RESTORED=%s\n' "$local_status"
}

userctl is-active --quiet pulseaudio.service
userctl is-active --quiet pulseaudio.socket
while read -r uptime rest < /proc/uptime; [ "${uptime%%.*}" -lt 140 ]; do
    sleep 2
done
trap restore EXIT
trap 'exit 1' HUP INT TERM
for cpu in 0 1 2 3 4 5 6 7; do
    state=/sys/devices/system/cpu/cpu$cpu/cpuidle/state1/disable
    [ "$(cat "$state")" = 0 ]
    case "$mode:$cpu" in
        off:*|little-off:[0-3]|big-off:[4-7])
            printf '1\n' > "$state"
            changed="$changed $state"
            ;;
    esac
done

audio_stopped=1
userctl stop pulseaudio.socket pulseaudio.service
sleep 3
printf 'M13WAKE_C2=%s, PulseAudio: ' "$mode"
userctl is-active pulseaudio.service || true
