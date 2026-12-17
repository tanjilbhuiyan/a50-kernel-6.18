#!/bin/bash
# M16.2 owner session: rotation, light, proximity and screen-off hub activity, sampled on the phone while the owner
# acts on host prompts. Same script on stock 4.14 and 6.18 (same ssp sysfs names), so every phase has a reference.
#   tools/m16/owner_checks.sh SSH_TARGET OUTFILE      e.g. root@10.15.19.82 (6.18 over USB) or root@<stock-ip>
# Reads only, except the legacy ssp enable writes (type*10+1 on / type*10 off) for light (5) and proximity (8),
# which are switched back off at the end. No output to the owner beyond the prompts; nothing private is printed.
set -u
T=${1:?ssh target}; OUT=${2:?output file}
SSHO=(-o BatchMode=yes -o ConnectTimeout=8 -o HostKeyAlias=192.168.0.171)
S=/sys/class/sensors
r() { timeout 20 ssh "${SSHO[@]}" "$T" "$1" 2>&1; }
log() { echo "[$(date +%T)] $*" | tee -a "$OUT"; }
ask() { echo; echo ">>> $*"; read -r -p ">>> press Enter when ready (owner) " _; log "PHASE $*"; }
# sample N seconds of one or more raw_data files, 1 Hz, on the phone (one ssh call per phase)
sample() {
    local n=$1; shift
    r "i=0; while [ \$i -lt $n ]; do i=\$((i+1)); l=\"t=\$(cut -d' ' -f1 /proc/uptime)\"; for s in $*; do l=\"\$l \$s=\$(cat $S/\$s/raw_data 2>&1)\"; done; echo \"\$l\"; sleep 1; done" | tee -a "$OUT"
}
hub() { r "echo irq=\$(grep -iE 'mailbox|chub|shub|nanohub' /proc/interrupts | tr -s ' ' | tr '\n' ';'); echo wake=\$(grep -iE 'chub|ssp|nanohub|sensor' /sys/kernel/debug/wakeup_sources 2>/dev/null | tr -s ' \t' ' ' | tr '\n' ';'); echo bat=\$(cat /sys/class/power_supply/battery/current_now /sys/class/power_supply/battery/status 2>/dev/null | tr '\n' ' ')" | tee -a "$OUT"; }

: > "$OUT"
log "START target=$T kernel=$(r 'uname -r') enable=$(r "cat $S/ssp_sensor/enable")"
ask "BASELINE: leave the phone flat on the table, screen on"
sample 8 accelerometer_sensor light_sensor proximity_sensor

ask "ROTATION: hold the phone upright, then turn it to landscape left, landscape right, back upright (20 s). Watch whether the UI rotates."
sample 20 accelerometer_sensor
read -r -p ">>> did the screen rotate with the phone? (y/n/partial) " a; log "OWNER rotation_ui=$a"

r "echo 51 > $S/ssp_sensor/enable; echo 81 > $S/ssp_sensor/enable" >/dev/null
ask "LIGHT: cover the top-front of the phone (near the earpiece) with your hand for 5 s, then hold it under a lamp/window (20 s)"
sample 20 light_sensor

ask "PROXIMITY: cover the earpiece area with a finger for 3 s, remove, repeat 3 times (20 s)"
sample 20 proximity_sensor
r "echo 50 > $S/ssp_sensor/enable; echo 80 > $S/ssp_sensor/enable" >/dev/null
log "restored enable=$(r "cat $S/ssp_sensor/enable")"

ask "SCREEN OFF: press the power key once so the screen goes off, then do not touch the phone (4 min)"
hub
sleep 240
hub
log "END"
