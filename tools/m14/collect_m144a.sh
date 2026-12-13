#!/bin/sh
# M14 close-out regression on the m144a image: S3-S9 sample (owner items include a call/SMS and A2DP) plus the
# automatic GPU/MIF scaling probe. One boot covers M14's "no hang across load/idle cycles" and the S3-S9 sample.
# Privacy: ofono properties are allowlisted and any 10+ digit run is masked.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
stage=$1
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m144a.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
mask() { sed -E 's/[0-9]{10,}/<digits>/g'; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops|SysMMU.*fault' || true; }
p() { cat "/sys/class/power_supply/$1/$2" 2>/dev/null; }
devf() { for d in 11500000.mali bus-mif; do printf '%s=%s/%s ' "$d" "$(cat /sys/class/devfreq/$d/cur_freq 2>/dev/null)" "$(cat /sys/class/devfreq/$d/governor 2>/dev/null)"; done; }
mem() { printf 'dma_buf=%s lomiri_kb=%s syscomp_kb=%s\n' "$(ls /sys/kernel/debug/dma_buf/bufinfo 2>/dev/null | wc -l)" "$(ps -o rss= -C lomiri 2>/dev/null | awk '{s+=$1} END {print s+0}')" "$(ps -o rss= -C lomiri-system-compositor 2>/dev/null | awk '{s+=$1} END {print s+0}')"; }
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
log "M144A_START uptime=$(up) kernel=$(uname -r)"
wait_up 100
log "M144A_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
log "M144A_S3 touch_irq=$(grep -a -c mip4 /proc/interrupts) input=$(ls /dev/input/event* 2>/dev/null | wc -l) keys=$(cat /proc/bus/input/devices 2>/dev/null | grep -c 'gpio-keys')"
log "M144A_S4 wifi=$(cat /sys/class/net/wlan0/operstate 2>/dev/null) wlbt=$(dmesg | grep -a -c scsc_wlbt)"
log "M144A_S5 udc=$(cat /sys/class/udc/*/state 2>/dev/null | head -1) usb_online=$(p usb online) ac_online=$(p ac online)"
log "M144A_S9 cap=$(p battery capacity) st=$(p battery status) i=$(p battery current_now) v=$(p battery voltage_now) t=$(p battery temp)"
log "M144A_DEVFREQ $(devf)"
log "M144A_MEM0 $(mem)"
log "M144A_S7 ofono idle state"
ofono_state | sed 's/^/    /' | tee -a "$OUT"
log "M144A_S7_NOW owner: place a call to this phone now (an SMS follows)"
wait_up 250
log "M144A_S7_DURING"
ofono_state | sed 's/^/    /' | tee -a "$OUT"
log "M144A_S7_END owner: end the call; now send an SMS to this phone"
wait_up 360
log "M144A_S7_AFTER_SMS cap=$(p battery capacity) faults=$(faults)"
log "M144A_S8_NOW owner: connect the Bluetooth speaker and start the 440 Hz tone (A2DP)"
wait_up 450
log "M144A_S8 state=$(systemctl is-active bluetooth 2>/dev/null) bt_dev=$(ls /sys/class/bluetooth/ 2>/dev/null | tr '\n' ' ')"
log "M144A_UI_NOW owner: scroll the app grid / open and close the app switcher now (UI smoothness check)"
log "M144A_VULKAN_NOW owner: a Vulkan cube window appears about 40 s from now for ~15 s - say whether it is visible"
log "M144A_MEM_APP_NOW owner: open and close an app, then leave the phone idle"
wait_up 620
log "M144A_MEM1 $(mem)"
log "M144A_SUSPEND_LIMIT state=$(cat /sys/power/state 2>/dev/null) mem_sleep=$(cat /sys/power/mem_sleep 2>/dev/null)"
log "M144A_S6_NOW owner: a 2 s 440 Hz tone plays now"
[ -x /usr/bin/aplay ] && timeout 5 aplay -q -f S16_LE -r 44100 -c 2 -d 2 /dev/zero 2>/dev/null
log "M144A_GRAPHICS_NOW automatic GLES + MIF scaling"
if [ -r "$stage/a50-gles-probe" ]; then
    tar -cf - -C "$stage" a50-gles-probe a50-vulkan-probe | sh "$stage/run_graphics_probes.sh" 2>&1 | tee -a "$OUT"
fi
for d in 11500000.mali bus-mif; do
    log "M144A_TRANS $d $(grep -E 'Total transition' /sys/class/devfreq/$d/trans_stat 2>/dev/null)"
done
log "M144A_DEVFREQ_END $(devf)"
log "M144A_PROBE frames=$(sed -n 's/.*scanned=\([0-9]*\).*/\1/p' /sys/devices/platform/148b0000.decon_f/g2b_stats 2>/dev/null) touch_irq=$(grep -a -c mip4 /proc/interrupts)"
log "faults=$(faults)"
log "M144A_DONE uptime=$(up)"
