#!/bin/sh
# M13.5 diagnostic (900 s, same m13m kernel): why do the A73 cores (4-7) wake 85-95 times/s while stock wakes
# them 2-37 times/s? Per-core windows of the c2 state and of the interrupt/timer delivery:
#   * c2 usage/time/rejected per core,
#   * per-CPU interrupt counts from /proc/interrupts, each row labelled NAME(IRQ)=cpu0/.../cpuN, plus a raw copy of
#     /proc/interrupts per snapshot in $LOG/m13n-irq/ (review M13-R4: the first version summed each row over the CPUs,
#     which lost the per-core vectors needed to tie A73 wake rates to particular timers),
#   * the derived wake rate and the share of time spent in c2.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m13n.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
cidle() { cat /sys/devices/system/cpu/cpu$1/cpuidle/state$2/$3 2>/dev/null; }
# Per-CPU counts with labels. The CPU count comes from the header line; IRQ names are the last field, matched exactly.
irq_fmt='NR==1 { nc=NF; next }
{ s=0; o=""; for (i=2; i<=nc+1; i++) { s+=$i; o=o (i>2 ? "/" : "") $i } sub(":", "", $1) }'
irq_sums() { awk "$irq_fmt"' s>0 { printf "%s(%s)=%s ", $NF, $1, o }' /proc/interrupts; }
irq_row() { awk -v n="$1" "$irq_fmt"' $NF==n { print o; exit }' /proc/interrupts; }
mkdir -p "$LOG/m13n-irq" 2>/dev/null
timer_rows() {
    for name in arch_timer mct_comp mct_tick0 mct_tick1 mct_tick2 mct_tick3; do
        printf '%s=%s ' "$name" "$(irq_row "$name")"
    done
}
snap() {
    t=$(up); printf 'T=%s ' "$t"
    cat /proc/interrupts > "$LOG/m13n-irq/$t.txt" 2>/dev/null
    for c in 0 1 2 3 4 5 6 7; do
        printf 'c%d=%s/%s/%s ' "$c" "$(cidle $c 1 usage)" "$(cidle $c 1 time)" "$(cidle $c 1 rejected)"
    done
    printf 'irq_tot=[%s] timers=[%s]\n' "$(irq_sums)" "$(timer_rows)"
}
log "M13N_START uptime=$(up) kernel=$(uname -r)"
wait_up 90
log "M13N_DRIVER current=$(cat /sys/devices/system/cpu/cpuidle/current_driver 2>/dev/null) gov=$(cat /sys/devices/system/cpu/cpuidle/current_governor 2>/dev/null)"
log "M13N_TICK broadcast=$(cat /sys/devices/system/clockevents/broadcast/current_device 2>/dev/null) nohz=$(grep -c . /sys/devices/system/cpu/nohz_full 2>/dev/null)"
log "M13N_BASE"
snap
w=0
while [ $w -lt 3 ]; do
    w=$((w + 1))
    log "M13N_WINDOW_START w=$w uptime=$(up)"
    snap
    end=$(( $(up) + 150 ))
    while [ "$(up)" -lt $end ]; do
        sleep 30
        snap
    done
    log "M13N_WINDOW_END w=$w uptime=$(up)"
done
log "M13N_FINAL"
snap
log "M13N_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
log "$(printf 'M13N_PROBE frames=%s touch_irq=%s udc=%s i=%s' \
    "$(sed -n 's/.*scanned=\([0-9]*\).*/\1/p' /sys/devices/platform/148b0000.decon_f/g2b_stats 2>/dev/null)" \
    "$(grep -a -c mip4 /proc/interrupts 2>/dev/null || echo 0)" \
    "$(cat /sys/class/udc/*/state 2>/dev/null | head -1)" \
    "$(cat /sys/class/power_supply/battery/current_now 2>/dev/null)")"
log "faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops')"
log "M13N_DONE uptime=$(up)"
