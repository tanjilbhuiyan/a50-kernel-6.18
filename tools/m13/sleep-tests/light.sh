#!/bin/sh
# light.sh N: one lighter sleep (exynos9610_sleep.light=N), woken by the MCT after 3 s; result in light-N.txt
N=$1; O=/home/phablet/.a50cam/light-$N.txt; S=/sys/power; P=/sys/module/exynos9610_sleep/parameters
for i in $(seq 1 25); do sudo -u phablet env XDG_RUNTIME_DIR=/run/user/32011 pactl list short sinks | grep -qE "RUNNING|IDLE" || break; sleep 1; done
I=$(busybox devmem 0x1186080c); K=$(busybox devmem 0x11860610); echo 2 > $P/stage; echo $(cat /run/a50-dvfs 2>/dev/null || echo 0) > $P/dvfs_steps; echo 0 > $P/pd_off; echo N > $P/wdt_through_sleep; echo none > $S/pm_test; echo $N > $P/light
{ echo "== light $N up $(cut -d. -f1 /proc/uptime) fb $(cat /sys/class/graphics/fb0/blank) success $(cat $S/suspend_stats/success)"; } > $O; sync
A=$(cat /run/a50-alarm 2>/dev/null); [ -z "$A" ] || { echo 0 > /sys/class/rtc/rtc0/wakealarm; echo +$A > /sys/class/rtc/rtc0/wakealarm; echo "alarm in $A s: $(cat /sys/class/rtc/rtc0/wakealarm) now $(cat /sys/class/rtc/rtc0/since_epoch)" >> $O; }
[ ! -s /run/a50-pad ] || python3 -I /run/pad.py $(cat /run/a50-pad) >> $O 2>&1; sync
M="light-sh-$N-$(cut -d" " -f1 /proc/uptime)"; echo "$M" > /dev/kmsg; { [ ! -s /run/a50-apmwdt ] || python3 -I /run/apmarm.py on $(cat /run/a50-apmwdt); } >> $O 2>&1; echo mem > $S/state 2>> $O; rc=$?; { [ ! -s /run/a50-apmwdt ] || python3 -I /run/apmarm.py off; } >> $O 2>&1
busybox devmem 0x1186080c 32 $I; echo 0 > $P/light
{ echo "rc=$rc up $(cut -d. -f1 /proc/uptime) success $(cat $S/suspend_stats/success) mask before $K now $(busybox devmem 0x11860610) failed $(tr '\n' ' ' < $S/suspend_stats/last_failed_step)"
  dmesg | sed "1,/$M/d" | grep -E "exynos9610-sleep: (light|groups|early|woke|wakeup|before light|after light|checkpoint)|PM: |SError|Oops|BUG|WARN" | cut -c1-210 | tail -50; echo "cpus $(cat /sys/devices/system/cpu/online)"; echo "== end"; } >> $O; sync
