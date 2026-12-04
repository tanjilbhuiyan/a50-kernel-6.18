#!/bin/sh
# M12.9 R: full S3-S9 regression on the integration build (no unsafe idle states, masks kept).
# S3 touch/keys, S4 Wi-Fi, S5 USB (this transport), S6 speaker, S7 LTE/call/SMS (owner places them),
# S8 A2DP (owner), S9 battery/charging + suspend limit, plus the app open/close memory review.
# Privacy: ofono properties are allowlisted and any 10+ digit run is masked; no numbers/SMS text/IMEI.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m12; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m129r.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
mask() { sed -E 's/[0-9]{10,}/<digits>/g'; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops' || true; }
p() { cat "/sys/class/power_supply/$1/$2" 2>/dev/null; }
mem() {
    printf 'dma_buf_objs=%s lomiri_rss_kb=%s lomiri_system_rss_kb=%s\n' \
        "$(ls /sys/kernel/debug/dma_buf/bufinfo 2>/dev/null | wc -l)" \
        "$(ps -o rss= -C lomiri 2>/dev/null | awk '{s+=$1} END {print s+0}')" \
        "$(ps -o rss= -C lomiri-system-compositor 2>/dev/null | awk '{s+=$1} END {print s+0}')"
}
ofono_state() {
    pick() { grep -o -E "'($1)': <[^<>]*>" | mask | tr '\n' ' '; echo; }
    call() { timeout 10 gdbus call --system --dest org.ofono --object-path "$1" --method "$2" 2>&1; }
    mods=$(call / org.ofono.Manager.GetModems)
    case "$mods" in *rror*) echo "ofono: $(echo "$mods" | head -c 160)"; return 0;; esac
    for m in $(echo "$mods" | grep -o -E "objectpath '/[a-z_0-9]+'" | sed -E "s/objectpath '(.*)'/\1/"); do
        echo "== modem $m"
        echo "  netreg: $(call "$m" org.ofono.NetworkRegistration.GetProperties | pick 'Status|Technology|Strength')"
        echo "  sim: $(call "$m" org.ofono.SimManager.GetProperties | pick 'Present')"
        echo "  calls: $(call "$m" org.ofono.VoiceCallManager.GetCalls | grep -o -E "'State': <'[a-z]+'>" | tr '\n' ' ')"
    done
}
log "M129R_START uptime=$(up) kernel=$(uname -r)"
wait_up 100
log "M129R_CMDLINE masks=$(tr ' ' '\n' < /proc/cmdline | grep -E '^systemd\.mask=' | sort | tr '\n' ' ')"
log "M129R_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
log "M129R_S3 touch_irq=$(grep -a -c mip4 /proc/interrupts) input=$(ls /dev/input/event* 2>/dev/null | wc -l) keys=$(cat /proc/bus/input/devices 2>/dev/null | grep -c 'gpio-keys')"
log "M129R_S4 wifi=$(cat /sys/class/net/wlan0/operstate 2>/dev/null) wlbt=$(dmesg | grep -a -c scsc_wlbt)"
log "M129R_S5 udc=$(cat /sys/class/udc/*/state 2>/dev/null | head -1) usb_online=$(p usb online) ac_online=$(p ac online)"
log "M129R_S9 cap=$(p battery capacity) st=$(p battery status) i=$(p battery current_now) v=$(p battery voltage_now) t=$(p battery temp)"
log "M129R_MEM0 $(mem)"
log "M129R_S7 ofono (owner: no action yet, this is the idle state)"
ofono_state | sed 's/^/    /' | tee -a "$OUT"
log "M129R_S7_NOW owner: place a call to this phone now (phones apart); an SMS follows"
wait_up 260
log "M129R_S7_DURING"
ofono_state | sed 's/^/    /' | tee -a "$OUT"
log "M129R_S7_END owner: end the call; now send an SMS to this phone"
wait_up 380
log "M129R_S7_AFTER_SMS cap=$(p battery capacity) faults=$(faults)"
log "M129R_S8_NOW owner: connect your Bluetooth speaker and start the 440 Hz tone (A2DP)"
wait_up 470
log "M129R_S8 state=$(systemctl is-active bluetooth 2>/dev/null) bt_dev=$(ls /sys/class/bluetooth/ 2>/dev/null | tr '\n' ' ')"
log "M129R_MEM_APP_NOW owner: open and close an app, then leave the phone idle"
wait_up 640
log "M129R_MEM1 $(mem)"
log "M129R_SUSPEND_LIMIT state=$(cat /sys/power/state 2>/dev/null) mem_sleep=$(cat /sys/power/mem_sleep 2>/dev/null) (suspend is an M13 item)"
log "M129R_S6_NOW owner: a 2 s 440 Hz tone plays now"
[ -x /usr/bin/aplay ] && timeout 5 aplay -q -f S16_LE -r 44100 -c 2 -d 2 /dev/zero 2>/dev/null
log "M129R_END"
log "M129R_S9_END cap=$(p battery capacity) st=$(p battery status) i=$(p battery current_now)"
log "M129R_PROBE frames=$(sed -n 's/.*scanned=\([0-9]*\).*/\1/p' /sys/devices/platform/148b0000.decon_f/g2b_stats 2>/dev/null) touch_irq=$(grep -a -c mip4 /proc/interrupts)"
log "faults=$(faults)"
log "M129R_DONE uptime=$(up)"
