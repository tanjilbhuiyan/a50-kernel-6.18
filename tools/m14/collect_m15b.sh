#!/bin/sh
# M13.5 ship verification + M14/M12 leftovers on the shipping image: C2/C3 residency and C3 counters, Wi-Fi autoconnect
# from boot, and the owner items (one call + SMS, one A2DP tone, UI scroll). No kernel change: same m144a binaries.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m15b.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops|SysMMU.*fault' || true; }
p() { cat "/sys/class/power_supply/$1/$2" 2>/dev/null; }
idle_states() {   # name/usage/time per state for cpu0 (A53) and cpu4 (A73)
    for c in 0 4; do
        for s in /sys/devices/system/cpu/cpu$c/cpuidle/state*; do
            printf 'cpu%s/%s=%s/%s/%sus ' "$c" "$(cat $s/name 2>/dev/null)" \
                "$(cat $s/usage 2>/dev/null)" "$(cat $s/time 2>/dev/null)" "$(cat $s/residency 2>/dev/null)"
        done
    done; echo
}
c3() { printf 'c3_success=%s c3_rejected=%s c3_request_us=%s\n' \
        "$(cat /sys/module/exynos_pmu/parameters/cpd_cl1_success 2>/dev/null)" \
        "$(cat /sys/module/exynos_pmu/parameters/cpd_cl1_rejected 2>/dev/null)" \
        "$(cat /sys/module/exynos_pmu/parameters/cpd_cl1_request_us 2>/dev/null)"; }
net() { printf 'wlan0=%s ip=%s ps=%s gw_ping=%s\n' "$(cat /sys/class/net/wlan0/operstate 2>/dev/null)" \
        "$(ip -4 addr show wlan0 2>/dev/null | sed -n 's/.*inet \([0-9.]*\).*/\1/p' | head -1)" \
        "$(iw dev wlan0 get power_save 2>/dev/null | sed 's/Power save: //')" \
        "$(ping -c 3 -W 1 -q 192.168.180.1 2>/dev/null | tail -1)" ; }
log "M15B_START uptime=$(up) kernel=$(uname -r)"
wait_up 130          # no manual Wi-Fi action before this point
log "M15B_AUTOCONNECT $(net)"
log "M15B_IDLE_BOOT $(idle_states)"
log "M15B_C3_BOOT $(c3)"
log "M15B_DEVFREQ $(for d in 11500000.mali bus-mif; do printf '%s=%s ' "$d" "$(cat /sys/class/devfreq/$d/cur_freq 2>/dev/null)"; done)"
log "M15B_S9 cap=$(p battery capacity) st=$(p battery status) i=$(p battery current_now) v=$(p battery voltage_now)"
# ~120 s of real idle: C3 should accumulate on the A73 cluster
wait_up 260
log "M15B_IDLE_120S $(idle_states)"
log "M15B_C3_120S $(c3)"
log "M15B_S7_NOW owner: place a call to this phone now (an SMS follows)"
wait_up 380
log "M15B_S7_END owner: end the call; now send an SMS"
wait_up 470
log "M15B_S7_AFTER_SMS cap=$(p battery capacity) faults=$(faults)"
log "M15B_S8_NOW owner: connect the Bluetooth speaker and start the 440 Hz tone (A2DP)"
log "M15B_UI_NOW owner: scroll the app grid / open and close the app switcher (UI smoothness check)"
wait_up 560
log "M15B_S8 bt=$(systemctl is-active bluetooth 2>/dev/null) devs=$(ls /sys/class/bluetooth/ 2>/dev/null | tr '\n' ' ')"
log "M15B_IDLE_430S $(idle_states)"
log "M15B_C3_430S $(c3)"
log "M15B_END $(net)"
log "faults=$(faults)"
log "M15B_DONE uptime=$(up)"
