#!/bin/sh
# slp.sh LEVEL: one dry run of system sleep up to LEVEL (freezer devices platform processors core); the kernel goes back by itself after 5 s
L=$1; G=${2:-1}; I=$(busybox devmem 0x1186080c); echo $G > /sys/module/exynos9610_sleep/parameters/stage; O=/home/phablet/.a50cam/slp-$L.txt; S=/sys/power
case $L in freezer|devices|platform|processors|core) ;; *) echo "bad level"; exit 1;; esac
grep -qw "$L" $S/pm_test || { echo "level not offered"; exit 1; }
# sound in use vetoes sleep: wait until PulseAudio has closed the device
for i in $(seq 1 25); do sudo -u phablet env XDG_RUNTIME_DIR=/run/user/32011 pactl list short sinks | grep -qE "RUNNING|IDLE" || break; sleep 1; done; w=$i
{ echo "== $L waited ${w}s up $(cut -d. -f1 /proc/uptime) mem_sleep $(cat $S/mem_sleep) fb $(cat /sys/class/graphics/fb0/blank)"
  echo $L > $S/pm_test; echo "pm_test $(cat $S/pm_test)"; } > $O; sync
n=$(dmesg | wc -l); sleep 1; echo mem > $S/state 2>> $O; rc=$?; echo none > $S/pm_test
busybox devmem 0x1186080c 32 $I  # the checkpoints set the Download mode marker
{ echo "state rc=$rc up $(cut -d. -f1 /proc/uptime)"; for f in success fail failed_freeze failed_suspend failed_suspend_late failed_suspend_noirq failed_resume last_failed_dev last_failed_step; do echo "$f $(tr '\n' ' ' < $S/suspend_stats/$f)"; done
  dmesg | tail -n +$((n+1)) | grep -iE "PM:|suspend|resume|sleep|error|fail|timed out|timeout|WARN|BUG|lockup|Oops|refus|abort|wakeup|checkpoint" | grep -viE "createProcessGroup|libprocessgroup" | cut -c1-170 | tail -70; echo "stage $G marker before $I after $(busybox devmem 0x1186080c)"; echo "== end"; } >> $O 2>&1; sync
