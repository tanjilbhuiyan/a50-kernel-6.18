#!/bin/sh
# Run over the approved C2 USB SSH session. Pass the stock calibration via
# M123_STOCK_CALIBRATION. Only the comparison result is printed.
set -eu
export LC_ALL=C
expected=${M123_STOCK_CALIBRATION:-}
unset M123_STOCK_CALIBRATION
case "$expected" in ''|0|*[!0-9]*) exit 1;; esac
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac

set -- /sys/bus/i2c/devices/*-0034/bringup_status
if [ "$#" -ne 1 ] || [ ! -r "$1" ]; then
    echo 'Amplifier status is unavailable'
    exit 1
fi
status=$(cat "$1")
for flag in probe_only=0 playback_gate=1 mtpex=1 rdc_present=1; do
    case " $status " in
        *" $flag "*) ;;
        *) echo "Amplifier status is missing $flag"; exit 1;;
    esac
done
current=$(amixer -c 0 cget 'name=TFA Calibration' | sed -n 's/^ *: values=//p')
if [ "$current" != "$expected" ]; then
    echo 'Calibration differs from stock or is unreadable'
    exit 1
fi
echo 'Calibration matches stock'
if dmesg | grep -Eq 'PAGE FAULT|hard LOCKUP|Internal error|Unable to handle kernel|Kernel panic'; then
    echo 'Kernel fault found before speaker check'
    exit 1
fi

audio() {
    timeout 15 runuser -u phablet -- env XDG_RUNTIME_DIR=/run/user/32011 \
        DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus "$@"
}
audio pactl list short sinks | grep -Eq '[[:space:]]sink\.primary-out[[:space:]]'
tone=$(mktemp /run/m123c2-tone.XXXXXX)
trap 'rm -f "$tone"' EXIT
python3 - "$tone" <<'PY'
import math
import struct
import sys
import wave

rate = 48000
length = 3 * rate
gain = 32767 * 10 ** (-36 / 20)
frames = bytearray()
for index in range(length):
    fade = min(1, index / 960, (length - 1 - index) / 960)
    sample = round(gain * fade * math.sin(2 * math.pi * 1000 * index / rate))
    frames.extend(struct.pack('<hh', sample, sample))
with wave.open(sys.argv[1], 'wb') as stream:
    stream.setparams((2, 2, rate, 0, 'NONE', 'not compressed'))
    stream.writeframes(frames)
PY
chmod 0644 "$tone"
audio paplay -d sink.primary-out "$tone"
echo 'Speaker playback returned success'
