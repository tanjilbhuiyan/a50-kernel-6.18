#!/bin/sh
# real.sh ALARM USB_ON PD_OFF DVFS PMIC LPM: one real SYS_SLEEP woken by the clock alarm; result in real.txt
O=/home/phablet/.a50cam/real.txt; S=/sys/power; P=/sys/module/exynos9610_sleep/parameters; A=$1
for i in $(seq 1 25); do sudo -u phablet env XDG_RUNTIME_DIR=/run/user/32011 pactl list short sinks | grep -qE "RUNNING|IDLE" || break; sleep 1; done
I=$(busybox devmem 0x1186080c)
echo 0 > $P/light; echo 0 > $P/light_groups; echo 2 > $P/stage; echo $2 > $P/usb_on; echo $3 > $P/pd_off; echo $4 > $P/dvfs_steps; [ $5 = 0 ] || echo $5 > $P/pmic; echo 1 > $P/wdt_through_sleep; echo none > $S/pm_test
[ "$6" = 0 ] || sh /home/phablet/.a50cam/lpmset.sh $6 > /run/lpm.txt
{ echo "== real sleep, alarm $A usb_on $2 pd_off $3 dvfs $4 pmic $5 lpm $6, up $(cut -d. -f1 /proc/uptime), mailbox to AP $(busybox devmem 0x1190002c)"; } > $O; sync
[ ! -s /run/a50-pad ] || python3 -I /run/pad.py $(cat /run/a50-pad) >> $O 2>&1; sync
# stock lowers both clusters to resume_freq before the sleep (ECT MINMAX_dvfs_cpucl0/1: 1053 and 1456 MHz); pad.py leaves them at the maximum. /run/a50-cpufreq: "1053000 1456000"
[ ! -s /run/a50-cpufreq ] || { read -r a b < /run/a50-cpufreq; for x in 0:$a 4:$b; do p=/sys/devices/system/cpu/cpufreq/policy${x%:*}; cat $p/cpuinfo_max_freq > $p/scaling_max_freq; echo userspace > $p/scaling_governor; echo ${x#*:} > $p/scaling_setspeed; done; sleep 0.2; }
echo "processor speed $(cat /sys/devices/system/cpu/cpufreq/policy*/scaling_cur_freq | tr '\n' ' ')kHz" >> $O; sync
[ ! -s /run/a50-hook ] || { sh /run/a50-hook >> $O 2>&1 || { echo "== end" >> $O; exit 1; }; sync; }  # one more change right before the sleep
M="real-sh-$(cut -d" " -f1 /proc/uptime)"; echo "$M" > /dev/kmsg
echo 0 > /sys/class/rtc/rtc0/wakealarm; echo +$A > /sys/class/rtc/rtc0/wakealarm; r0=$(cat /sys/class/rtc/rtc0/since_epoch)
{ [ ! -s /run/a50-apmwdt ] || python3 -I /run/apmarm.py on $(cat /run/a50-apmwdt); } >> $O 2>&1; echo mem > $S/state 2>> $O; rc=$?; { [ ! -s /run/a50-apmwdt ] || python3 -I /run/apmarm.py off; } >> $O 2>&1; r1=$(cat /sys/class/rtc/rtc0/since_epoch)
busybox devmem 0x1186080c 32 $I; echo N > $P/wdt_through_sleep; echo 0 > $P/dvfs_steps; echo 0 > $P/usb_on
{ echo "rc=$rc clock advanced $((r1-r0)) s, success $(cat $S/suspend_stats/success) failed $(tr '\n' ' ' < $S/suspend_stats/last_failed_dev) $(tr '\n' ' ' < $S/suspend_stats/last_failed_step)"
  dmesg | sed "1,/$M/d" | grep -E "exynos9610-sleep: (PSCI|light|early|woke|wakeup|before|after|entering|DTZPC|USB|checkpoint s2 (psci|cpu|pend|resume|exit))|is off after|Resume caused|PM: |SError|Oops|BUG|WARN|timed out" | cut -c1-190 | tail -60; echo "cpus $(cat /sys/devices/system/cpu/online)"; echo "== end"; } >> $O; sync
