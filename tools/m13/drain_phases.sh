#!/bin/bash
# Screen-off drain in alternating phases inside one unplugged session. Run as root on the phone, detached:
#   systemd-run --unit=a50drain bash /run/drain_phases.sh
# Waits up to 30 min for the cable to be pulled, switches the screen off, then alternates the memory floor
# (low = the kernel decides, high = 1014 MHz as before ryu). Result: /userdata/a50-drain.txt
OUT=/userdata/a50-drain.txt; M=/sys/class/devfreq/bus-mif; BAT=/sys/class/power_supply/battery; LOW=$(cat $M/min_freq)
echo "$(uname -r) $(cat /proc/uptime | cut -d. -f1) low=$LOW" > $OUT
trap 'echo $LOW > $M/min_freq; echo END >> $OUT; sync' EXIT
for i in $(seq 900); do [ "$(cat /sys/class/power_supply/usb/online)$(cat /sys/class/power_supply/ac/online)" = 00 ] && break; sleep 2; done
[ "$(cat /sys/class/power_supply/usb/online)" = 0 ] || { echo "cable never pulled" >> $OUT; exit; }
sleep 5; gdbus call --system --dest com.canonical.Unity.Screen --object-path /com/canonical/Unity/Screen --method com.canonical.Unity.Screen.setScreenPowerMode off 0 >/dev/null
sleep 25
for r in 1 2 3; do for p in low high; do
	[ $p = low ] && echo $LOW > $M/min_freq || echo 1014000000 > $M/min_freq
	sleep 8; s=
	for i in $(seq 13); do sleep 4; s="$s $(($(cat $BAT/current_now) / 1000))"; done
	echo "$r $p mif=$(($(cat $M/cur_freq) / 1000000)) blank=$(cat /sys/class/graphics/fb0/blank) usb=$(cat /sys/class/power_supply/usb/online) mean=$(echo $s | tr ' ' '\n' | awk '{t+=$1} END {printf "%d", t/NR}') :$s" >> $OUT
done; done
