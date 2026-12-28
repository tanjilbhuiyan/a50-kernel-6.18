#!/bin/bash
# What uses the current with the screen off: one part off at a time, a normal phase in between, one unplugged session.
# Run as root on the phone, detached: systemd-run --unit=a50parts bash /run/drain_parts.sh   ("dry" = cable in, 4 s per phase)
# Everything is switched back at the end. Result: /userdata/a50-parts.txt
OUT=/userdata/a50-parts.txt; BAT=/sys/class/power_supply/battery; U=/sys/class/power_supply/usb/online; DRY=$1; N=9; [ "$DRY" ] && N=1
modem() { for m in ril_0 ril_1; do gdbus call --system --dest org.ofono --object-path /$m --method org.ofono.Modem.SetProperty Online "<$1>" >/dev/null 2>&1; done; }
big() { for c in 7 6 5 4; do echo $1 > /sys/devices/system/cpu/cpu$c/online; done; }
loops() { P=$(lxc-info -n android -pH); for s in secure_storage wlbtd; do nsenter -t $P -m -p -r -w /system/bin/setprop ctl.$1 $s; done; }
sw() { case $1 in wifi) nmcli radio wifi $2;; modem) [ $2 = on ] && modem true || modem false;; bigcores) [ $2 = on ] && big 1 || big 0;; loops) [ $2 = on ] && loops start || loops stop;; esac; }
state() { echo "wifi=$(nmcli radio wifi) modem=$(gdbus call --system --dest org.ofono --object-path /ril_0 --method org.ofono.Modem.GetProperties | grep -oE "Online': <[a-z]+" | grep -oE '[a-z]+$') cpus=$(cat /sys/devices/system/cpu/online)"; }
measure() { sleep $([ "$DRY" ] && echo 2 || echo 9); s=; for i in $(seq $N); do sleep 4; s="$s $(($(cat $BAT/current_now) / 1000))"; done
	echo "$1 blank=$(cat /sys/class/graphics/fb0/blank) usb=$(cat $U) mean=$(echo $s | tr ' ' '\n' | awk '{t+=$1} END {printf "%d", t/NR}') :$s | $(state)" >> $OUT; }
echo "$(uname -r) $(cut -d. -f1 /proc/uptime) $DRY" > $OUT
trap 'for p in bigcores modem wifi loops; do sw $p on; done; echo END >> $OUT; sync' EXIT
if [ -z "$DRY" ]; then
	for i in $(seq 900); do [ "$(cat $U)" = 0 ] && break; sleep 2; done
	[ "$(cat $U)" = 0 ] || { echo "cable never pulled" >> $OUT; exit; }
	sleep 5; gdbus call --system --dest com.canonical.Unity.Screen --object-path /com/canonical/Unity/Screen --method com.canonical.Unity.Screen.setScreenPowerMode off 0 >/dev/null; sleep 20
fi
measure normal
for p in wifi modem bigcores loops; do sw $p off; measure "$p off"; sw $p on; measure normal; done
