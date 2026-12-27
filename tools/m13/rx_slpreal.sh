#!/bin/sh
# slpreal.sh MASK [cable]: with "cable" it does not wait for the cable to be out; real system sleep once the cable is out (waits up to 30 min); power key wakes. One buzz = goes to sleep, two = awake again
M=${1:-0x20000}; O=/home/phablet/.a50cam/slpreal.txt; S=/sys/power; P=/sys/module/exynos9610_sleep/parameters; V=/sys/class/leds/vibrator
buzz() { echo 250 > $V/duration 2>/dev/null; echo 1 > $V/activate 2>/dev/null; sleep 1; }
C=$2; usb() { [ "$C" = cable ] && echo 0 || cat /sys/class/power_supply/usb/online; }
echo "== real sleep, mask $M, armed at up $(cut -d. -f1 /proc/uptime)" > $O; sync
for i in $(seq 1 900); do [ "$(usb)" = 0 ] && break; sleep 2; done
[ "$(usb)" = 0 ] || { echo "cable was not unplugged, nothing done" >> $O; echo "== end" >> $O; exit 0; }
sleep 10; for i in $(seq 1 45); do [ "$(cat /sys/class/graphics/fb0/blank)" = 4 ] && ! sudo -u phablet env XDG_RUNTIME_DIR=/run/user/32011 pactl list short sinks | grep -qE "RUNNING|IDLE" && break; sleep 1; done
I=$(busybox devmem 0x1186080c); echo 2 > $P/stage; echo $M > $P/extra_wake_mask; echo 1 > $P/wdt_through_sleep; echo none > $S/pm_test
buzz; sleep 2
for t in 1 2 3; do
  [ "$(usb)" = 0 ] || { echo "cable is in again" >> $O; break; }
  s0=$(cat $S/suspend_stats/success); r0=$(cat /sys/class/rtc/rtc0/since_epoch); u0=$(cut -d. -f1 /proc/uptime)
  echo "try $t up $u0 fb $(cat /sys/class/graphics/fb0/blank) battery $(cat /sys/class/power_supply/battery/capacity) mask $(cat $P/extra_wake_mask)" >> $O; sync
  echo mem > $S/state 2>> $O; rc=$?
  busybox devmem 0x1186080c 32 $I; r1=$(cat /sys/class/rtc/rtc0/since_epoch)
  echo "try $t rc=$rc success $s0 -> $(cat $S/suspend_stats/success) clock on the chip advanced $((r1-r0)) s, kernel uptime $(( $(cut -d. -f1 /proc/uptime)-u0 )) s, last_failed $(tr '\n' ' ' < $S/suspend_stats/last_failed_dev) $(tr '\n' ' ' < $S/suspend_stats/last_failed_step)" >> $O; sync
  [ $rc = 0 ] && break; sleep 5
done
echo N > $P/wdt_through_sleep; echo 0 > $P/extra_wake_mask
buzz; buzz
{ dmesg | grep -E "exynos9610-sleep: (PSCI|woke|early|wakeup|entering|wait|entry|before|after)|PM: suspend|A50SLP" | cut -c1-200; dmesg | grep -cE "Power domain .* failed"; echo "cpus $(cat /sys/devices/system/cpu/online) wlan0 $(cat /sys/class/net/wlan0/operstate)"; echo "== end"; } >> $O 2>&1; dmesg > /home/phablet/.a50cam/slpreal-dmesg.txt; sync
