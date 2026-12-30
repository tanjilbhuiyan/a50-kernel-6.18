#!/bin/sh
# parts.sh: hands-free check of the parts of tickets T02 to T06 on the phone (idle, USB-C roles, torch, GPS, USB copy); about 15 s
u() { cat /sys/devices/system/cpu/cpu*/cpuidle/state$1/usage 2>/dev/null | tr '\n' ' '; }
echo "IDLE $(dmesg | grep -c 'CPU power management ready') ready; states: $(cat /sys/devices/system/cpu/cpu0/cpuidle/state*/name /sys/devices/system/cpu/cpu4/cpuidle/state*/name | tr '\n' ' ')"
a=$(u 1); sleep 5; b=$(u 1); echo "IDLE state 1 per core in 5 s: $(for i in 1 2 3 4 5 6 7 8; do echo -n "$(( $(echo $b | cut -d' ' -f$i) - $(echo $a | cut -d' ' -f$i) )) "; done)"
p=/sys/class/typec/port0; echo "USB-C power $(cat $p/power_role) data $(cat $p/data_role) partner $([ -e /sys/class/typec/port0-partner ] && echo yes || echo no)"
for r in /sys/class/regulator/*; do [ "$(cat $r/name 2>/dev/null)" = usb-vbus ] && echo "USB supply $(cat $r/state) users $(cat $r/num_users)"; done
echo "CHARGER $(for s in battery ac usb; do echo -n "$s=$(cat /sys/class/power_supply/$s/status 2>/dev/null)/$(cat /sys/class/power_supply/$s/online 2>/dev/null) "; done)"
t=/sys/class/leds/torch; echo 1 > $t/brightness; sleep 0.3; on=$(cat $t/brightness); echo 0 > $t/brightness; echo "TORCH on=$on off=$(cat $t/brightness)"
echo "GPS node $(ls /dev/gnss* 2>/dev/null | tr '\n' ' ') gpsd $(pgrep -f 'gpsd' | wc -l) messages: $(dmesg | grep -v ' init: ' | grep -iE 'gnss' | grep -viE 'error|fail' | wc -l), errors $(dmesg | grep -v ' init: ' | grep -iE 'gnss' | grep -ciE 'error|fail|bad|full')"
echo "MTP node $(ls /dev/mtp_usb 2>/dev/null) server $(pgrep -c mtp-server)"
echo "PARTS errors $(dmesg | grep -v ' init: ' | grep -E 'sm5713|typec|exynos-pmu|f_mtp|gnss' | grep -ciE 'error|fail|cannot|not confirmed|timed out')"; dmesg | grep -v ' init: ' | grep -E 'sm5713|typec|exynos-pmu|f_mtp' | grep -iE 'error|fail|cannot|not confirmed|timed out' | cut -c1-140 | head -5
