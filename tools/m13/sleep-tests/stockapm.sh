#!/bin/sh
# stockapm.sh ALARM: on the stock 4.14 kernel (boot-stock-usb.img), one sleep with only Wi-Fi on (run only.sh wifi before), the events of the
# APM printed by the kernel itself (debugfs). Runs alone: start it over USB, switch the screen off, unplug the cable. It waits for both.
# Result in /userdata/a50-stockapm.txt (survives a crash). The first try with screen on and cable in crashed (2026-12-31).
A=${1:-6}; O=/userdata/a50-stockapm.txt; D=/sys/kernel/debug/acpm_framework; S=/sys/kernel/debug/suspend_stats
st() { echo "$1: up $(cut -d. -f1 /proc/uptime) mifdn $(cat $D/mifdn_count) $(grep -E '^(success|fail):' $S | tr '\n' ' ') rtc $(cat /sys/class/rtc/rtc0/since_epoch)"; }
echo "a50apm 900000000000" > /sys/power/wake_lock; { uname -r; st armed; } > $O 2>&1; sync
i=0; while [ $i -lt 300 ]; do
  c=0; for f in /sys/class/power_supply/ac/online /sys/class/power_supply/usb/online; do [ "$(cat $f)" = 0 ] || c=1; done
  [ $c = 0 ] && [ "$(cat /sys/class/backlight/*/brightness | sort -n | tail -1)" = 0 ] && break; i=$((i + 1)); sleep 2; done
[ $i -lt 300 ] || { echo "not started: cable in or screen on for 10 min" >> $O; echo a50apm > /sys/power/wake_unlock; exit 1; }
sleep 8; M="a50apm-$(cut -d' ' -f1 /proc/uptime)"; echo 1 > $D/log_level; echo "$M" > /dev/kmsg; { st before; } >> $O 2>&1; sync
echo 0 > /sys/class/rtc/rtc0/wakealarm; echo +$A > /sys/class/rtc/rtc0/wakealarm
echo a50apm > /sys/power/wake_unlock; echo mem > /sys/power/state; rc=$?; echo "a50apm 300000000000" > /sys/power/wake_lock
sleep 1; echo 0 > $D/log_level; { echo "rc=$rc"; st after; echo "reason $(tr '\n' ' ' < /sys/kernel/wakeup_reasons/last_resume_reason) $(cat /sys/kernel/wakeup_reasons/last_suspend_time)"
  dmesg | sed "1,/$M/d"; echo "== end"; } >> $O 2>&1; sync; echo a50apm > /sys/power/wake_unlock
