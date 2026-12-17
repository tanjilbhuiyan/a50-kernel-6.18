#!/bin/sh
# M16.2 experiment (same m16k kernel): trigger a full CHUB reset from sysfs after boot (contexthub_reset force_load=1,
# which runs the block_reset path: pmucal assert/release_config, TZPC SMC, BAAW config, BL+OS download, ssp re-init)
# and check whether the hub then reports the magnetometer + proximity in its connect bitmap.
export LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m16; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m16l.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops|SysMMU.*fault' || true; }
ssp() { dmesg | grep -a -E "\[SSP\]|sensor is not connected|enable_sensor" | tail -12 | sed 's/^/    /'; }
raws() { for s in accelerometer_sensor light_sensor proximity_sensor magnetic_sensor; do
    printf '%s=%s ' "$s" "$(cat /sys/class/sensors/$s/raw_data 2>&1 | head -1)"; done; echo; }
spec() { strings -n 3 /sys/class/sensors/ssp_sensor/sensor_spec 2>/dev/null | tr '\n' ' ' | head -c 400; echo; }
P=/sys/devices/platform/11980000.contexthub
log "M16L_START uptime=$(up) kernel=$(uname -r)"
wait_up 130
log "M16L_BEFORE_RAW $(raws)"
log "M16L_BEFORE_SPEC $(spec)"
log "M16L_BEFORE_SSP"; ssp | tee -a "$OUT"
log "M16L_BEFORE_ALIVE $(cat $P/alive 2>&1 | head -1)"
log "M16L_RESET_NOW (write 1 > $P/reset)"
printf '1\n' > $P/reset 2>&1; log "M16L_RESET_RC=$? uptime=$(up)"
sleep 15
log "M16L_AFTER_RAW $(raws)"
log "M16L_AFTER_SPEC $(spec)"
log "M16L_AFTER_SSP"; ssp | tee -a "$OUT"
log "M16L_RESET_DMESG"
dmesg | grep -a -iE "contexthub_reset|tzpc|pmucal|shub|chub|reset|alive|download" | tail -40 | sed 's/^/    /' | tee -a "$OUT"
sleep 10
log "M16L_AFTER2_RAW $(raws)"
log "faults=$(faults)"
log "M16L_DONE uptime=$(up)"
