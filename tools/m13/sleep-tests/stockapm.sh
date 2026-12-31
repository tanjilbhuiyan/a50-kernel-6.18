#!/bin/sh
# stockapm.sh ALARM: on the stock 4.14 kernel with stock-apmlog.patch, one sleep with modem and Wi-Fi interface on, the events of the
# APM printed by the kernel itself (debugfs log_level; the unpatched kernel prints nothing). Runs alone: start it over USB, switch the screen off, unplug the cable. It waits for the cable, up to 60 min, and switches the screen off itself.
# Result in /userdata/a50-stockapm.txt (survives a crash). The first try with screen on and cable in crashed (2026-12-31).
A=${1:-6}; O=/userdata/a50-stockapm.txt; D=/sys/kernel/debug/acpm_framework; S=/sys/kernel/debug/suspend_stats
st() { echo "$1: up $(cut -d. -f1 /proc/uptime) mifdn $(cat $D/mifdn_count) $(grep -E '^(success|fail):' $S | tr '\n' ' ') rtc $(cat /sys/class/rtc/rtc0/since_epoch)"; }
echo "a50apm 7200000000000" > /sys/power/wake_lock; systemctl stop sensorfwd; ip link set wlan0 up  # stock refuses to sleep when its Wi-Fi driver fails
for e in /sys/class/input/input*; do [ "$(cat $e/name)" != sec_touchscreen ] || echo 0 > $e/enabled; done  # else about 1500 interrupts per second
 { uname -r; st armed; } > $O 2>&1; sync
# stock refuses every sleep while wlan0 is not up (20 of 20 tries on 2026-12-31, armed 49 s after the start): do not arm before it is
wu() { ip link show wlan0 2>/dev/null | grep -q "[<,]UP[,>]"; }
i=0; until wu; do ip link set wlan0 up 2>/dev/null; i=$((i + 1)); [ $i -lt 45 ] || { echo "not armed: wlan0 is not up" >> $O; echo a50apm > /sys/power/wake_unlock; exit 1; }; sleep 2; done
st "ready, wlan0 up" >> $O 2>&1; sync
# unplugging lights the screen again: switch it off here, not by hand
off() { dbus-send --system --print-reply --dest=com.canonical.Unity.Screen /com/canonical/Unity/Screen com.canonical.Unity.Screen.setScreenPowerMode string:off int32:0 > /dev/null 2>&1; }
i=0; while [ $i -lt 1800 ]; do
  c=0; for f in /sys/class/power_supply/ac/online /sys/class/power_supply/usb/online; do [ "$(cat $f)" = 0 ] || c=1; done
  [ $c = 0 ] && { [ "$(cat /sys/class/backlight/*/brightness | sort -n | tail -1)" = 0 ] && break; off; sleep 3; }; i=$((i + 1)); sleep 2; done
[ $i -lt 1800 ] || { echo "not started: cable in or screen on for 60 min" >> $O; echo a50apm > /sys/power/wake_unlock; exit 1; }
sleep 8; { st before; } >> $O 2>&1; sync
# Wi-Fi often ends the sleep at once (WAKEUP_STAT 0x80020000, memory never off): repeat until mifdn_count rises; from try 13 on without Wi-Fi
n=0; while [ $n -lt 20 ]; do n=$((n + 1)); [ $n = 13 ] && { nmcli radio wifi off; sleep 3; }
  for f in /sys/class/power_supply/ac/online /sys/class/power_supply/usb/online; do [ "$(cat $f)" = 0 ] || { echo "cable in, stop" >> $O; break 2; }; done
  wu || { ip link set wlan0 up; sleep 2; }
  m0=$(cat $D/mifdn_count); M="a50apm-try-$n-$(cut -d' ' -f1 /proc/uptime)"; echo 1 > $D/log_level; echo "$M" > /dev/kmsg
  echo 0 > /sys/class/rtc/rtc0/wakealarm; echo +$A > /sys/class/rtc/rtc0/wakealarm
  echo a50apm > /sys/power/wake_unlock; echo mem > /sys/power/state; rc=$?; echo "a50apm 300000000000" > /sys/power/wake_lock
  echo 1 > $D/log_level; echo 0 > $D/log_level; m1=$(cat $D/mifdn_count)
  echo "try $n rc=$rc mifdn $m0 -> $m1 wlan $(cat /sys/class/net/wlan0/operstate 2>/dev/null) asleep $(cat /sys/kernel/wakeup_reasons/last_suspend_time) reason $(tr '\n' ' ' < /sys/kernel/wakeup_reasons/last_resume_reason)" >> $O; sync
  [ "$m1" -gt "$m0" ] && { dmesg | sed "1,/$M/d" >> $O; break; }
  sleep 2; done
nmcli radio wifi on; for e in /sys/class/input/input*; do [ "$(cat $e/name)" != sec_touchscreen ] || echo 1 > $e/enabled; done; { st after; echo "== end"; } >> $O 2>&1; sync; echo a50apm > /sys/power/wake_unlock
