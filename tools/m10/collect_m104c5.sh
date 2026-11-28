#!/bin/sh
# M10.4 C5: PulseAudio through the Android audio HAL on 6.18, for one boot (started detached by run_m104c5.sh).
# C4 images (B2b5 + CONFIG_COMPAT_32BIT_TIME=y: the 32-bit audio HAL runs and registers IDevicesFactory). The one
# variable: at ~150 s this collector unmounts the ADR-0005 read-only bind over /etc/pulse/touch.pa (nothing is written;
# the stock file is checked by hash) and restarts the phablet user's pulseaudio.service, so PulseAudio loads
# module-droid-discover as on stock. Then, as phablet: pactl info/cards/sinks/sources, one paplay of a 4 s 1 kHz tone at
# -36 dBFS on sink.primary-out (the stock droid sink) (owner listens; retried once if it hangs, as seen on stock in M0.4), and a 5 s parecord
# from source.primary-in (stock droid source) (stats only, recording deleted). TFA calibration checked before/after (never printed).
# The overlay returns at the next 6.18 boot; the runner restores stock anyway.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1; printf 'RC=%s\n' "$?"; }
wait_up() { while read -r up rest < /proc/uptime; do [ "${up%%.*}" -ge "$1" ] && break; sleep 1; done; }
kmsg() { echo "M104C5: $*" > /dev/kmsg; printf '%s uptime=%s\n' "$*" "$(cut -d' ' -f1 /proc/uptime)"; }
UENV="XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus"
asuser() { timeout "$1" runuser -u phablet -- env $UENV sh -c "$2" 2>&1; printf 'RC=%s\n' "$?"; }
la() { capture lxc-attach -n android -- /system/bin/sh -c "$1"; }
halfds() { la 'p=$(pidof android.hardware.audio.service); echo pid=$p; ls -l /proc/$p/fd 2>/dev/null | grep -c /dev/snd; ls -l /proc/$p/fd 2>/dev/null | grep /dev/snd'; }
W=/run/m104c5; mkdir -p "$W"; chmod 755 "$W"
capture uname -r
wait_up 150
capture cat /proc/uptime
printf '\nM104C5_BEFORE\n'
capture sh -c 'grep " /etc/pulse/touch.pa " /proc/self/mountinfo; sha256sum /etc/pulse/touch.pa'
capture systemctl show a50-audio-route.service a50-audio-hidl-compat.service -p Id -p LoadState -p UnitFileState -p ActiveState -p SubState -p Result
la 'getprop init.svc.vendor.audio-hal'
halfds
printf 'pactl info (overlay):\n'; asuser 10 'pactl info | head -n 20; pactl list short sinks'
cal_match() { v=$(amixer -c 0 cget "name=TFA Calibration" 2>/dev/null | sed -n 's/^ *: values=//p')
    [ -n "$v" ] && [ -s /run/m104c5-expect ] && [ "$v" = "$(cat /run/m104c5-expect)" ]; }
gate=ok
cal_match && echo "M104C5_CALIBRATION matches the stock record (value not printed)" || gate="calibration differs or unreadable"
grep -q ' /etc/pulse/touch.pa ' /proc/self/mountinfo || gate="ADR-0005 overlay not mounted (unexpected)"
dmesg | grep -q -E 'Unable to handle|SError|Internal error|BUG:' && gate="kernel fault before test"
printf '\nM104C5_GATE %s\n' "$gate"
if [ "$gate" = ok ]; then
    printf '\nM104C5_OVERLAY_OFF\n'
    umount /etc/pulse/touch.pa; printf 'umount rc=%s\n' "$?"
    s=$(sha256sum /etc/pulse/touch.pa | cut -d' ' -f1)
    [ "$s" = 04046fa3fa4ff1247705034f42fe03457d57414cdb7a9336e74246419666ccd0 ] && echo "stock touch.pa visible (sha ok)" || echo "UNEXPECTED touch.pa sha $s"
    kmsg "pulseaudio restart"
    asuser 30 'systemctl --user restart pulseaudio.service; systemctl --user show pulseaudio.service -p ActiveState -p SubState -p Result'
    i=0; while [ $i -lt 20 ]; do timeout 5 runuser -u phablet -- env $UENV pactl info >/dev/null 2>&1 && break; sleep 1; i=$((i + 1)); done
    printf 'pactl ready after %s s\n' "$i"
    printf '\nM104C5_PULSE\n'
    asuser 15 'pactl info; pactl list short cards; pactl list short sinks; pactl list short sources; pactl list short modules | grep -i droid'
    halfds
    capture sh -c 'for p in /proc/asound/card0/pcm*/sub0/status; do s=$(head -n 1 $p); [ "$s" = closed ] || echo "$p $s"; done'
    capture sh -c "journalctl -b --no-pager -o short-monotonic _SYSTEMD_USER_UNIT=pulseaudio.service -n 60"
    python3 - "$W/tone.wav" <<'EOF_TONE'
import math, struct, sys, wave
rate, n, amp, f = 48000, 4 * 48000, 10 ** (-36 / 20), 960
fr = bytearray()
for i in range(n):
    g = min(1.0, i / f, (n - 1 - i) / f)
    s = int(round(32767 * amp * g * math.sin(2 * math.pi * 1000 * i / rate))); fr += struct.pack('<hh', s, s)
w = wave.open(sys.argv[1], 'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(rate); w.writeframes(bytes(fr)); w.close()
EOF_TONE
    chmod 644 "$W/tone.wav"
    printf '\nM104C5_TONE\n'
    wait_up 200
    for t in 1 2; do
        kmsg "paplay $t start"
        ( sleep 1.5; capture sh -c 'for p in /proc/asound/card0/pcm*/sub0/status; do s=$(head -n 1 $p); [ "$s" = closed ] || echo "$p $s"; done'; halfds ) > "$W/snap$t.txt" 2>&1 &
        asuser 15 "paplay -d sink.primary-out $W/tone.wav" > "$W/paplay$t.txt"; wait
        rc=$(sed -n 's/^RC=//p' "$W/paplay$t.txt" | tail -n 1)
        kmsg "paplay $t end rc=$rc"; cat "$W/paplay$t.txt" "$W/snap$t.txt"
        [ "$rc" = 0 ] && break
    done
    printf '\nM104C5_RECORD\n'
    kmsg "parecord start"
    asuser 15 "timeout 6 parecord -d source.primary-in --file-format=wav --channels=2 --rate=48000 $W/rec.wav; true"
    kmsg "parecord end"
    python3 - "$W/rec.wav" <<'EOF_STATS'
import math, struct, sys, wave
try:
    w = wave.open(sys.argv[1], 'rb')
except Exception as e:
    print('M104C5_REC_ERROR', e); sys.exit(0)
n = w.getnframes(); ch = w.getnchannels(); raw = w.readframes(n); sw = w.getsampwidth()
print('M104C5_REC_FRAMES %d rate %d channels %d width %d' % (n, w.getframerate(), ch, sw))
if sw == 2 and n > 9600:
    s = struct.unpack('<%dh' % (len(raw) // 2), raw)
    for c in range(ch):
        x = s[c::ch][4800:]; m = sum(x) / len(x); e = sum((v - m) ** 2 for v in x) / len(x)
        d = sum((x[i] - x[i - 1]) ** 2 for i in range(1, len(x))) / (len(x) - 1); pk = max(abs(v) for v in x)
        db = lambda p: 10 * math.log10(p / 32768.0 ** 2) if p > 0 else float('-inf')
        print('M104C5_REC_CH%d rms_dbfs=%.1f peak_dbfs=%.1f dc=%.1f hf_ratio=%.2f' % (c, db(e), 20 * math.log10(pk / 32768.0) if pk else float('-inf'), m, d / e if e else 0))
EOF_STATS
    rm -f "$W/rec.wav"
    cal_match && echo "M104C5_CALIBRATION_AFTER matches the stock record" || echo "M104C5_CALIBRATION_AFTER DIFFERS or unreadable"
fi
printf '\nM104C5_AFTER\n'
capture sh -c "dmesg | grep -a -E 'M104C5|tfa_start|_tfa98xx_(mute|stop)|data abort|undefined exception|Transaction timeout\\(1\\)|received signal' | tail -n 60"
capture sh -c "dmesg | grep -c -E 'Unable to handle|SError|Internal error|BUG:'"
rm -f /run/m104c5-expect
printf '\nM104C5_DONE\n'
