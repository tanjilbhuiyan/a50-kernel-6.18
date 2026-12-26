#!/bin/sh
# M13.6 on rvx: start the PMIC clock driver by hand and compare the clock with the uptime. About 10 s.
# Registering rtc0 also sets the system clock from it (CONFIG_RTC_HCTOSYS); the offset to NTP time is printed.
d=/sys/bus/platform/devices/s2mpu09-rtc
up() { cut -d' ' -f1 /proc/uptime; }
lost() { dmesg | grep -a -c 'A50ACPM timeout'; }
rails() { for r in /sys/class/regulator/regulator.*; do cat "$r/state" 2>/dev/null; done | sort | uniq -c | tr '\n' ' '; }
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
[ -e $d ] || { echo "no $d"; exit 1; }
[ -e /sys/class/rtc/rtc0 ] && { echo "rtc0 exists already"; exit 1; }
echo "BEFORE lost=$(lost) rails: $(rails)"
s0=$(date +%s); u0=$(up)
echo "" > $d/driver_override            # empty, so that the normal id table match applies
echo s2mpu09-rtc > /sys/bus/platform/drivers_probe
sleep 1
echo "DRIVER $(readlink $d/driver)"; dmesg | grep -a -iE 's5m|s2mpu09-rtc|rtc0|acpm.*timeout' | tail -8
if [ -e /sys/class/rtc/rtc0 ]; then
	for i in 1 2 3; do echo "RTC $(cat /sys/class/rtc/rtc0/date) $(cat /sys/class/rtc/rtc0/time) epoch=$(cat /sys/class/rtc/rtc0/since_epoch) uptime=$(up)"; sleep 2; done
	r=$(cat /sys/class/rtc/rtc0/since_epoch); u=$(up)
	echo "OFFSET rtc minus system time before the start: $(awk -v r="$r" -v s="$s0" -v a="$u0" -v b="$u" 'BEGIN{printf "%.1f", r - (s + b - a)}') s, hctosys=$(cat /sys/class/rtc/rtc0/hctosys)"
fi
echo "AFTER lost=$(lost) rails: $(rails)"
