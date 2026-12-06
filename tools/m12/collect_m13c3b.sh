#!/bin/sh
# M13.5 C3 steady state (c3b): same image as the c3a trial. Arms the A73 cluster power-down right after boot and
# samples it for 10 minutes: cluster request counters, per-core c2 (usage/time/rejected), current, faults.
# Output also persisted to /var/log/m13/m13c3b.txt. Runs pinned to cpu1 so cpu0 stays quiet.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m13c3b.txt; : > "$OUT" 2>/dev/null
params=/sys/module/exynos_pmu/parameters
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
snap() {
    printf 'T=%s c3=%s ok=%s rej=%s req_us=%s ' "$(up)" "$(cat $params/cpd_cl1)" \
        "$(cat $params/cpd_cl1_success)" "$(cat $params/cpd_cl1_rejected)" "$(cat $params/cpd_cl1_request_us)"
    for cpu in 4 5 6 7; do
        s=/sys/devices/system/cpu/cpu$cpu/cpuidle/state1
        printf 'c%s=%s/%s/%s ' "$cpu" "$(cat $s/usage)" "$(cat $s/time)" "$(cat $s/rejected)"
    done
    printf 'i=%s cap=%s st=%s\n' "$(cat /sys/class/power_supply/battery/current_now 2>/dev/null)" \
        "$(cat /sys/class/power_supply/battery/capacity 2>/dev/null)" \
        "$(cat /sys/class/power_supply/battery/status 2>/dev/null)"
}
log "M13C3B_START uptime=$(up) kernel=$(uname -r)"
i=0
while [ "$(systemctl is-system-running 2>/dev/null)" != running ] && [ $i -lt 60 ]; do sleep 2; i=$((i + 1)); done
log "M13C3B_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l) online=$(cat /sys/devices/system/cpu/online)"
log "M13C3B_BASE"
snap
printf '1\n' > $params/cpd_cl1
log "M13C3B_ARMED at=$(up)"
n=0
while [ $n -lt 10 ]; do
    n=$((n + 1)); sleep 60; snap
done
printf '0\n' > $params/cpd_cl1
log "M13C3B_DISARMED at=$(up)"
snap
log "M13C3B_PROBE frames=%s udc=%s display=$(cat /sys/class/graphics/fb0/blank 2>/dev/null)" \
    "$(sed -n 's/.*scanned=\([0-9]*\).*/\1/p' /sys/devices/platform/148b0000.decon_f/g2b_stats 2>/dev/null)" \
    "$(cat /sys/class/udc/*/state 2>/dev/null | head -1)"
log "faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops')"
log "M13C3B_DONE uptime=$(up)"
