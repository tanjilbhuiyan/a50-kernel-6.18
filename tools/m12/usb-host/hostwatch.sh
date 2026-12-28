# record what happens when an accessory is plugged in; reads only, mounts nothing
O=/run/a50-otg.txt; : > $O; last=""; n=$(dmesg | wc -l); P=$(ls -d /sys/class/typec/port[0-9] | head -1); V=""; for r in /sys/class/regulator/*; do [ "$(cat $r/name)" = usb-vbus ] && V=$r; done
for i in $(seq 7200); do
 s="power=$(cat $P/power_role) data=$(cat $P/data_role) 5V=$(cat $V/state) ac=$(cat /sys/class/power_supply/ac/online) usb=$(cat /sys/class/power_supply/usb/online) bat=$(cat /sys/class/power_supply/battery/status) devices=$(ls /sys/bus/usb/devices | grep -vE ':|^usb' | tr '\n' ' ')"
 [ "$s" != "$last" ] && { echo "$(cut -d' ' -f1 /proc/uptime) $s I=$(cat /sys/class/power_supply/battery/current_now)" >> $O; last="$s"; }
 sleep 0.5
done
