#!/bin/sh
# M11 post-M11 C7: copy of tools/m10/collect_m104c7.sh with one fix — the pre-A2DP gate matched the substring "BUG:"
# inside userspace "DEBUG:" lines (Telepathy), so it aborted with "kernel fault before test" on the S9 boot at 140 s
# without attempting the A2DP part. The gate now matches real kernel fault signatures only. Procedure otherwise
# unchanged (owner speaker in pairing mode; 3 s 440 Hz tone through the paired speaker; unpair; Bluetooth blocked).
# M10.4 C7: Bluetooth A2DP with PulseAudio on the Android audio HAL from boot (started detached by run_m104c7.sh).
# Unchanged C6 images (C4 kernel + I6 runtime; C6 verified speaker/microphone through PulseAudio). C6 could not test
# A2DP (owner's speaker not nearby). Same M9.4 procedure: owner puts the speaker in pairing mode from ~150 s; scan up to
# 180 s, pair, connect, 3 s 440 Hz sine on the bluez sink (owner listens), disconnect, remove the pairing, Bluetooth
# blocked again. Also records multi-user and PulseAudio state. No mixer change; calibration checked (never printed).
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1; printf 'RC=%s\n' "$?"; }
wait_up() { while read -r up rest < /proc/uptime; do [ "${up%%.*}" -ge "$1" ] && break; sleep 1; done; }
kmsg() { echo "M104C7: $*" > /dev/kmsg; printf '%s uptime=%s\n' "$*" "$(cut -d' ' -f1 /proc/uptime)"; }
UENV="XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus"
asuser() { timeout "$1" runuser -u phablet -- env $UENV sh -c "$2" 2>&1; printf 'RC=%s\n' "$?"; }
pa() { timeout 15 runuser -u phablet -- env $UENV "$@" 2>&1; }
capture uname -r
wait_up 140
capture cat /proc/uptime
printf '\nM104C7_STATE\n'
capture systemctl show -p SystemState -p NFailedUnits
capture systemctl show bluetooth.service bluebinder.service -p Id -p ActiveState -p SubState -p NRestarts
asuser 15 'systemctl --user show pulseaudio.service -p ActiveState -p NRestarts; pactl list short sinks'
cal_match() { v=$(amixer -c 0 cget "name=TFA Calibration" 2>/dev/null | sed -n 's/^ *: values=//p')
    [ -n "$v" ] && [ -s /run/m104c7-expect ] && [ "$v" = "$(cat /run/m104c7-expect)" ]; }
gate=ok
cal_match && echo "M104C7_CALIBRATION matches the stock record (value not printed)" || gate="calibration differs or unreadable"
dmesg | grep -q -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP' && gate="kernel fault before test"
pa pactl list short sinks | grep -q 'sink.primary-out' || gate="no droid sink"
printf '\nM104C7_GATE %s\n' "$gate"
if [ "$gate" = ok ]; then
    wait_up 150
    printf '\nM104C7_A2DP uptime=%s (owner: speaker in pairing mode)\n' "$(cut -d' ' -f1 /proc/uptime)"
    urf() { gdbus call --system --dest org.freedesktop.URfkill --object-path /org/freedesktop/URfkill --method org.freedesktop.URfkill.Block 2 "$1" 2>&1; }
    printf 'urfkill_unblock=%s\n' "$(urf false)"
    i=0; while [ $i -lt 20 ]; do [ -e /sys/class/bluetooth/hci0 ] && break; sleep 1; i=$((i + 1)); done
    printf 'hci0_after_s=%s\n' "$i"; sleep 3
    bluetoothctl power on 2>&1 | tail -n 2
    pick=; t=0; best=-999
    while [ $t -lt 180 ] && [ -z "$pick" ]; do
        timeout 12 bluetoothctl --timeout 10 scan on >/dev/null 2>&1
        for a in $(bluetoothctl devices | awk '{print $2}'); do
            info=$(bluetoothctl info "$a" 2>/dev/null)
            echo "$info" | grep -q -E 'UUID: Audio Sink|0000110b-' || continue
            rssi=$(echo "$info" | awk '/RSSI:/{print $2; exit}' | tr -d '()'); rssi=${rssi:--100}
            case "$rssi" in 0x*) rssi=$(printf '%d' "$rssi" 2>/dev/null || echo -100);; esac
            [ "$rssi" -gt "$best" ] 2>/dev/null && { best=$rssi; pick=$a; }
        done
        t=$((t + 12))
    done
    printf 'devices_seen=%s audio_sink_found=%s after_s=%s\n' "$(bluetoothctl devices | wc -l)" "$([ -n "$pick" ] && echo yes || echo no)" "$t"
    if [ -n "$pick" ]; then
        timeout 40 bluetoothctl --agent NoInputNoOutput pair "$pick" 2>&1 | tail -n 3
        bluetoothctl trust "$pick" 2>&1 | tail -n 1
        timeout 30 bluetoothctl connect "$pick" 2>&1 | tail -n 2
        sleep 6
        sink=$(pa pactl list short sinks | awk '/bluez/{print $2; exit}')
        printf 'M104C7_A2DP_SINK present=%s\n' "$([ -n "$sink" ] && echo yes || echo no)"
        if [ -n "$sink" ]; then
            kmsg "a2dp tone start"
            m=$(pa pactl load-module module-sine sink="$sink" frequency=440); echo "sine_module=$m"; sleep 3
            pa pactl unload-module "$m"; kmsg "a2dp tone end"
            pa pactl list sinks | grep -A3 -E "Name: $sink" | grep -E 'State|Sample'
        fi
        timeout 20 bluetoothctl disconnect "$pick" 2>&1 | tail -n 1
        timeout 20 bluetoothctl remove "$pick" 2>&1 | tail -n 1
    fi
    printf 'urfkill_block_at_end=%s\n' "$(urf true)"
    cal_match && echo "M104C7_CALIBRATION_AFTER matches the stock record" || echo "M104C7_CALIBRATION_AFTER DIFFERS or unreadable"
fi
printf '\nM104C7_AFTER\n'
capture systemctl show bluetooth.service -p ActiveState -p NRestarts
capture sh -c "dmesg | grep -a -E 'M104C7|scsc_bt|hci|data abort|received signal 11' | tail -n 40"
capture sh -c "dmesg | grep -c -E 'Unable to handle|SError|Internal error|BUG:'"
rm -f /run/m104c7-expect
printf '\nM104C7_DONE\n'
