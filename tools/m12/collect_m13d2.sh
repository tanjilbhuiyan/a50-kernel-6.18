#!/bin/sh
# M13.5 drain comparison (one boot, same conditions): panel blanked, C2-only for 5 min, then C3 armed for 5 min.
# Waits for the phone to be unplugged (status Discharging) before starting, so the owner can unplug any time after boot.
# Samples every 30 s: current, capacity, status, charge counter, brightness. Output /var/log/m13/m13d2.txt.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m13d2.txt; : > "$OUT" 2>/dev/null
params=/sys/module/exynos_pmu/parameters
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
p() { cat /sys/class/power_supply/battery/$1 2>/dev/null; }
snap() {
    printf 'T=%s i=%s cap=%s st=%s cc=%s bl=%s\n' "$(up)" "$(p current_now)" "$(p capacity)" \
        "$(p status)" "$(p charge_counter)" "$(cat /sys/class/graphics/fb0/blank 2>/dev/null)" | tee -a "$OUT"
}
log "M13D2_START uptime=$(up) kernel=$(uname -r)"
i=0
while [ "$(systemctl is-system-running 2>/dev/null)" != running ] && [ $i -lt 60 ]; do sleep 2; i=$((i + 1)); done
echo m13drain > /sys/power/wake_lock 2>/dev/null
echo 1 > /sys/class/graphics/fb0/blank 2>/dev/null
log "M13D2_READY panel=$(cat /sys/class/graphics/fb0/blank 2>/dev/null) (owner: unplug the USB cable now)"
i=0
while [ "$(p status)" != Discharging ] && [ $i -lt 48 ]; do sleep 5; i=$((i + 1)); done
log "M13D2_UNPLUGGED at=$(up) st=$(p status)"
printf '0\n' > $params/cpd_cl1 2>/dev/null
log "M13D2_PHASE c3_off"
n=0; while [ $n -lt 8 ]; do n=$((n + 1)); snap; sleep 30; done
log "M13D2_PHASE c3_on"
printf '1\n' > $params/cpd_cl1 2>/dev/null
n=0; while [ $n -lt 8 ]; do n=$((n + 1)); snap; sleep 30; done
log "M13D2_C3 ok=$(cat $params/cpd_cl1_success) rej=$(cat $params/cpd_cl1_rejected)" 2>/dev/null
printf '0\n' > $params/cpd_cl1 2>/dev/null
echo 0 > /sys/class/graphics/fb0/blank 2>/dev/null
echo "" > /sys/power/wake_lock 2>/dev/null
snap
log "faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops')"
log "M13D2_DONE uptime=$(up)"
