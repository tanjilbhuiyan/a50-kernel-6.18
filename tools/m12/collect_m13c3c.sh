#!/bin/sh
# M13.5 C3 attribution (c3c): why do the A73 cores still take 41-77 c2 entries/s with the cluster mode armed,
# while stock takes 2-37/s? Two windows in one boot, C3 off then on, with per-IRQ/per-CPU deltas for cpus 4-7:
#   * per-core c2 entries/s and residency for each window,
#   * the top interrupt sources (summed over cpus 4-7) per window,
#   * the C3 request counters in the ON window.
# Output /var/log/m13/m13c3c.txt. Runs pinned to cpu1.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m13c3c.txt; : > "$OUT" 2>/dev/null
params=/sys/module/exynos_pmu/parameters
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
T=/tmp/m13c3c.$$
irq_agg() { awk '/^ *[0-9]+:/ { a=$6; b=$7; c=$8; d=$9; if (a ~ /^[0-9]+$/) { print $1, a+b+c+d } }' /proc/interrupts; }
c2() {
    for cpu in 4 5 6 7; do
        s=/sys/devices/system/cpu/cpu$cpu/cpuidle/state1
        printf 'c%s=%s/%s ' "$cpu" "$(cat $s/usage)" "$(cat $s/time)"
    done
}
window() { # $1 = label, $2 = seconds
    irq_agg > "$T.a"; c0=$(c2); t0=$(up)
    sleep "$2"
    irq_agg > "$T.b"; c1=$(c2); t1=$(up)
    log "M13C3C_WINDOW $1 dt=$((t1 - t0)) $c0 -> $c1"
    log "  top irq deltas (cpus 4-7):"
    awk 'NR==FNR { a[$1]=$2; next } { d=$2-a[$1]; if (d>0) printf "%s %d\n", $1, d }' "$T.a" "$T.b" | sort -k2 -nr | head -8 | sed 's/^/    /' | tee -a "$OUT"
}
log "M13C3C_START uptime=$(up) kernel=$(uname -r)"
i=0
while [ "$(systemctl is-system-running 2>/dev/null)" != running ] && [ $i -lt 60 ]; do sleep 2; i=$((i + 1)); done
log "M13C3C_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
printf '0\n' > $params/cpd_cl1
sleep 10
window "c3_off" 120
printf '1\n' > $params/cpd_cl1
log "M13C3C_ARMED at=$(up)"
sleep 20
window "c3_on" 120
log "M13C3C_C3 ok=$(cat $params/cpd_cl1_success) rej=$(cat $params/cpd_cl1_rejected) req_us=$(cat $params/cpd_cl1_request_us)"
printf '0\n' > $params/cpd_cl1
log "M13C3C_DISARMED at=$(up)"
log "faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops')"
log "M13C3C_DONE uptime=$(up)"
rm -f "$T.a" "$T.b"
