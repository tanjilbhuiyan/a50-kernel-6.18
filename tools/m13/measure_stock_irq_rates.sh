#!/bin/sh
# Stock 4.14 reference: per-CPU arch_timer and mct_tick interrupt rates plus cpuidle residency over a fixed window.
# Read-only; run on the phone (root SSH). Prints one line per window.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
irq_cpu() { grep -m1 -E "^ *[0-9]+:.*$1\$|^ *[0-9]+:.*$1 " /proc/interrupts | awk '{ for (i=2;i<=9;i++) printf "%s ", ($i ~ /^[0-9]+$/ ? $i : 0) }'; }
snap() {
    printf 'T=%s ' "$(cut -d. -f1 /proc/uptime)"
    printf 'arch_timer=[%s] ' "$(irq_cpu arch_timer)"
    for n in mct_comp mct_tick0 mct_tick1 mct_tick2 mct_tick3 mct_tick4 mct_tick5 mct_tick6 mct_tick7; do
        printf '%s=[%s] ' "$n" "$(irq_cpu $n)"
    done
    printf 'c2='
    for c in 0 1 2 3 4 5 6 7; do printf 'c%s:%s/%s ' "$c" "$(cat /sys/devices/system/cpu/cpu$c/cpuidle/state1/usage 2>/dev/null)" "$(cat /sys/devices/system/cpu/cpu$c/cpuidle/state1/time 2>/dev/null)"; done
    echo
}
snap
sleep 120
snap
