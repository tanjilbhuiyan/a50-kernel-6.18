#!/bin/bash
# M16.2 owner session: rotation, light, proximity and screen-off hub activity, sampled on the phone (1 Hz) while the
# owner follows a fixed timed schedule (no terminal input needed). Same script on stock 4.14 and 6.18 (same ssp sysfs
# names), so every phase has a reference.
#   tools/m16/owner_checks.sh SSH_TARGET OUTFILE      e.g. root@10.15.19.82 (6.18 over USB) or root@<stock-ip>
# Owner schedule, counted from "go" (the script prints the same):
#   0-25 s   phone upright in the hand; at 5 s turn to landscape left, 12 s landscape right, 19 s back upright
#   25-50 s  light: cover the top-front (earpiece area) with the hand until 37 s, then hold under a lamp/window
#   50-75 s  proximity: finger over the earpiece area for ~3 s, off ~3 s, three times
#   75 s     press the power key once (screen off), then leave the phone untouched for 4 min
# Writes only the legacy ssp enable switches for light (5) and proximity (8): on (type*10+1) for the session, off at
# the end. Nothing private is printed.
set -u
T=${1:?ssh target}; OUT=${2:?output file}
SSHO=(-o BatchMode=yes -o ConnectTimeout=8 -o HostKeyAlias=192.168.0.171)
S=/sys/class/sensors
r() { timeout "${LIMIT:-30}" ssh "${SSHO[@]}" "$T" "$1" 2>&1; }
log() { echo "[$(date +%T)] $*" | tee -a "$OUT"; }
hub() { r "echo irq=\$(grep -iE 'mailbox|chub|shub|nanohub' /proc/interrupts | tr -s ' ' | tr '\n' ';'); echo wake=\$(grep -iE 'chub|ssp|nanohub|sensor' /sys/kernel/debug/wakeup_sources 2>/dev/null | tr -s ' \t' ' ' | tr '\n' ';'); echo bat=\$(cat /sys/class/power_supply/battery/current_now /sys/class/power_supply/battery/status 2>/dev/null | tr '\n' ' '); echo bl=\$(cat /sys/class/backlight/*/brightness 2>/dev/null | head -1)" | tee -a "$OUT"; }

: > "$OUT"
log "START target=$T kernel=$(r 'uname -r') enable=$(r "cat $S/ssp_sensor/enable")"
r "echo 51 > $S/ssp_sensor/enable; echo 81 > $S/ssp_sensor/enable" >/dev/null
log "GO (t=0): rotation 0-25 s, light 25-50 s, proximity 50-75 s, power key at 75 s"
# 75 s of 1 Hz samples in one remote loop, each line tagged with the seconds since go
LIMIT=110 r "i=0; while [ \$i -lt 75 ]; do echo \"s=\$i acc=\$(cat $S/accelerometer_sensor/raw_data) light=\$(cat $S/light_sensor/raw_data) prox=\$(cat $S/proximity_sensor/raw_data 2>&1)\"; i=\$((i+1)); sleep 1; done" | tee -a "$OUT"
r "echo 50 > $S/ssp_sensor/enable; echo 80 > $S/ssp_sensor/enable" >/dev/null
log "sensors restored, enable=$(r "cat $S/ssp_sensor/enable"); SCREEN OFF window starts"
sleep 10
hub
sleep 240
hub
log "END"
