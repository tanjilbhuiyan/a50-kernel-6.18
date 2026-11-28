#!/bin/sh
# M10.4 C6: PulseAudio on the Android audio HAL from boot (started detached by run_m104c6.sh).
# C4 kernel with the I6 runtime (the ADR-0005 touch.pa overlay hook removed; tools/m10/make_i6_runtime.py): the one
# variable vs C5's runtime unmount. Checks: no overlay, stock touch.pa, multi-user state, droid card/sinks/source from
# boot, HAL fds; then as phablet a -36 dBFS 4 s paplay on sink.primary-out (owner listens, ~200 s), a 5 s parecord from
# source.primary-in (stats only, deleted), and the M9.4 A2DP check (owner's speaker in pairing mode from ~230 s:
# scan up to 120 s, pair, connect, 3 s 440 Hz tone, remove pairing, Bluetooth blocked again). Calibration checked.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1; printf 'RC=%s\n' "$?"; }
wait_up() { while read -r up rest < /proc/uptime; do [ "${up%%.*}" -ge "$1" ] && break; sleep 1; done; }
kmsg() { echo "M104C6: $*" > /dev/kmsg; printf '%s uptime=%s\n' "$*" "$(cut -d' ' -f1 /proc/uptime)"; }
UENV="XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus"
asuser() { timeout "$1" runuser -u phablet -- env $UENV sh -c "$2" 2>&1; printf 'RC=%s\n' "$?"; }
pa() { timeout 15 runuser -u phablet -- env $UENV "$@" 2>&1; }
la() { capture lxc-attach -n android -- /system/bin/sh -c "$1"; }
halfds() { la 'p=$(pidof android.hardware.audio.service); echo pid=$p; ls -l /proc/$p/fd 2>/dev/null | grep /dev/snd'; }
pcms() { capture sh -c 'for p in /proc/asound/card0/pcm*/sub0/status; do s=$(head -n 1 $p); [ "$s" = closed ] || echo "$p $s"; done'; }
W=/run/m104c6; install -d -o phablet -g phablet -m 0700 "$W"
capture uname -r
capture sh -c 'zcat /proc/config.gz 2>/dev/null | grep -E "COMPAT_32BIT_TIME|HIGH_RES_TIMERS"'
wait_up 150
capture cat /proc/uptime
printf '\nM104C6_RUNTIME\n'
capture sh -c 'grep -c " /etc/pulse/touch.pa " /proc/self/mountinfo; sha256sum /etc/pulse/touch.pa; ls /run/a50-m75; systemctl show a50-defer-audio.service -p LoadState -p ActiveState'
capture systemctl show -p SystemState -p NFailedUnits
capture sh -c 'systemctl --failed --no-legend --plain | head -n 20'
capture systemctl show a50-audio-route.service a50-audio-hidl-compat.service -p Id -p UnitFileState -p ActiveState -p SubState -p Result
printf '\nM104C6_PULSE\n'
asuser 15 'systemctl --user show pulseaudio.service -p ActiveState -p SubState -p NRestarts; pactl info | grep -E "Default (Sink|Source)"; pactl list short cards; pactl list short sinks; pactl list short sources; pactl list short modules | grep -i droid'
capture sh -c "journalctl -b --no-pager -o short-monotonic _SYSTEMD_USER_UNIT=pulseaudio.service -n 40"
la 'getprop init.svc.vendor.audio-hal'
halfds
cal_match() { v=$(amixer -c 0 cget "name=TFA Calibration" 2>/dev/null | sed -n 's/^ *: values=//p')
    [ -n "$v" ] && [ -s /run/m104c6-expect ] && [ "$v" = "$(cat /run/m104c6-expect)" ]; }
gate=ok
cal_match && echo "M104C6_CALIBRATION matches the stock record (value not printed)" || gate="calibration differs or unreadable"
grep -q ' /etc/pulse/touch.pa ' /proc/self/mountinfo && gate="ADR-0005 overlay still mounted"
dmesg | grep -q -E 'Unable to handle|SError|Internal error|BUG:' && gate="kernel fault before test"
pa pactl list short sinks | grep -q 'sink.primary-out' || gate="no droid sink"
printf '\nM104C6_GATE %s\n' "$gate"
if [ "$gate" = ok ]; then
    python3 - "$W/tone.wav" <<'EOF_TONE'
import math, struct, sys, wave
rate, n, amp, f = 48000, 4 * 48000, 10 ** (-36 / 20), 960
fr = bytearray()
for i in range(n):
    g = min(1.0, i / f, (n - 1 - i) / f)
    s = int(round(32767 * amp * g * math.sin(2 * math.pi * 1000 * i / rate))); fr += struct.pack('<hh', s, s)
w = wave.open(sys.argv[1], 'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(rate); w.writeframes(bytes(fr)); w.close()
EOF_TONE
    chmod 644 "$W/tone.wav"; chown phablet:phablet "$W/tone.wav"
    printf '\nM104C6_TONE\n'
    wait_up 200
    for t in 1 2; do
        kmsg "paplay $t start"
        ( sleep 1.5; pcms; halfds ) > "/run/m104c6-snap$t.txt" 2>&1 &
        asuser 15 "paplay -d sink.primary-out $W/tone.wav" > "/run/m104c6-paplay$t.txt"; wait
        rc=$(sed -n 's/^RC=//p' "/run/m104c6-paplay$t.txt" | tail -n 1)
        kmsg "paplay $t end rc=$rc"; cat "/run/m104c6-paplay$t.txt" "/run/m104c6-snap$t.txt"
        [ "$rc" = 0 ] && break
    done
    printf '\nM104C6_RECORD\n'
    kmsg "parecord start"
    ( sleep 2; pcms; halfds ) > /run/m104c6-recsnap.txt 2>&1 &
    asuser 15 "timeout 6 parecord -d source.primary-in --file-format=wav --channels=2 --rate=48000 $W/rec.wav; true"; wait
    kmsg "parecord end"; cat /run/m104c6-recsnap.txt
    python3 - "$W/rec.wav" <<'EOF_STATS'
import math, struct, sys, wave
try:
    w = wave.open(sys.argv[1], 'rb')
except Exception as e:
    print('M104C6_REC_ERROR', e); sys.exit(0)
n = w.getnframes(); ch = w.getnchannels(); raw = w.readframes(n); sw = w.getsampwidth()
print('M104C6_REC_FRAMES %d rate %d channels %d width %d' % (n, w.getframerate(), ch, sw))
if sw == 2 and n > 9600:
    s = struct.unpack('<%dh' % (len(raw) // 2), raw)
    for c in range(ch):
        x = s[c::ch][4800:]; m = sum(x) / len(x); e = sum((v - m) ** 2 for v in x) / len(x)
        d = sum((x[i] - x[i - 1]) ** 2 for i in range(1, len(x))) / (len(x) - 1); pk = max(abs(v) for v in x)
        db = lambda p: 10 * math.log10(p / 32768.0 ** 2) if p > 0 else float('-inf')
        print('M104C6_REC_CH%d rms_dbfs=%.1f peak_dbfs=%.1f dc=%.1f hf_ratio=%.2f' % (c, db(e), 20 * math.log10(pk / 32768.0) if pk else float('-inf'), m, d / e if e else 0))
EOF_STATS
    rm -f "$W/rec.wav"
    printf '\nM104C6_A2DP uptime=%s (owner: speaker in pairing mode)\n' "$(cut -d' ' -f1 /proc/uptime)"
    urf() { gdbus call --system --dest org.freedesktop.URfkill --object-path /org/freedesktop/URfkill --method org.freedesktop.URfkill.Block 2 "$1" 2>&1; }
    printf 'urfkill_unblock=%s\n' "$(urf false)"
    i=0; while [ $i -lt 20 ]; do [ -e /sys/class/bluetooth/hci0 ] && break; sleep 1; i=$((i + 1)); done
    printf 'hci0_after_s=%s\n' "$i"; sleep 3
    bluetoothctl power on 2>&1 | tail -n 2
    pick=; t=0; best=-999
    while [ $t -lt 120 ] && [ -z "$pick" ]; do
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
        printf 'M104C6_A2DP_SINK present=%s\n' "$([ -n "$sink" ] && echo yes || echo no)"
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
    cal_match && echo "M104C6_CALIBRATION_AFTER matches the stock record" || echo "M104C6_CALIBRATION_AFTER DIFFERS or unreadable"
fi
printf '\nM104C6_AFTER\n'
capture sh -c "dmesg | grep -a -E 'M104C6|tfa_start|_tfa98xx_stop|data abort|undefined exception|Transaction timeout\\(1\\)|received signal 11' | tail -n 60"
capture sh -c "dmesg | grep -c -E 'Unable to handle|SError|Internal error|BUG:'"
rm -f /run/m104c6-expect
printf '\nM104C6_DONE\n'
