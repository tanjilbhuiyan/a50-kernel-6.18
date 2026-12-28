P=$(ls -d /sys/class/typec/port[0-9] 2>/dev/null | head -1)
echo "port: power=$(cat $P/power_role) data=$(cat $P/data_role) partner=$(ls -d ${P}-partner 2>/dev/null | wc -l) role=$(cat /sys/class/usb_role/*/role)"
for s in usb ac battery; do echo "$s: online=$(cat /sys/class/power_supply/$s/online 2>/dev/null) status=$(cat /sys/class/power_supply/$s/status 2>/dev/null)"; done
echo "current $(cat /sys/class/power_supply/battery/current_now) uA, udc $(cat /sys/class/udc/*/state)"
for r in /sys/class/regulator/*; do [ "$(cat $r/name)" = usb-vbus ] && echo "5 V output: $(cat $r/state), users $(cat $r/num_users)"; done
grep sm5713 /proc/interrupts | awk '{s=0; for(i=2;i<=9;i++) s+=$i; print "irq", $NF, s}'
dmesg | grep -iE "sm5713|typec|role" | cut -c1-140 | tail -15
