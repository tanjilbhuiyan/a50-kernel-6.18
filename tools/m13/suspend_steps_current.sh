# current during "only the processor off" (light 1) and "whole-chip idle" (light 2), battery only with the cable in; $1 = list, $2 = ms
B=/sys/class/power_supply/battery; P=/sys/module/exynos9610_sleep/parameters; O=/userdata/a50-steps.txt; echo "$(uname -r) up $(cut -d. -f1 /proc/uptime) list $1 ms $2" > $O
log() { echo "$*" >> $O; sync $O; }
D=/sys/module/suspend/parameters/pm_test_delay
T="/sys/bus/platform/drivers/sm5713-torch/13840000.i2c:pmic@49:torch"; TD=$(dirname $T); TN=$(basename $T); log "flash light driver $T"; [ -n "$TN" ] && echo $TN > $TD/unbind
trap '[ -e $TD/$TN ] || echo $TN > $TD/bind; echo none > /sys/power/pm_test; echo 5 > $D; python3 -I /run/chg.py on >> $O; log "faults $(dmesg | grep -cE "SError|Unhandled fault|Oops:") cpus $(cat /sys/devices/system/cpu/online)"; log END' EXIT
python3 -I /run/chg.py off >> $O
off() { n=0; for i in $(seq 40); do [ $((i%8)) = 3 ] && gdbus call --system --dest com.canonical.Unity.Screen --object-path /com/canonical/Unity/Screen --method com.canonical.Unity.Screen.setScreenPowerMode off 0 >/dev/null; if [ "$(cat /sys/class/graphics/fb0/blank)" = 4 ]; then n=$((n+1)); else n=0; fi; [ $n -ge 3 ] && break; sleep 1; done; }
echo $2 > $D; echo 0 > $P/light
off; sleep 3; s=; for i in 1 2 3; do s="$s $((-$(cat $B/current_now)/1000))"; sleep 3; done; log "awake, screen off:$s"
for N in $1; do off; M="step-$N-$(cut -d' ' -f1 /proc/uptime)"; echo "$M" > /dev/kmsg; log "to $N"; echo $N > /sys/power/pm_test
 echo mem > /sys/power/state 2>> $O; rc=$?; a=$((-$(cat $B/current_now)/1000)); c=$(python3 -I /run/chg.py read | cut -c1-14); sleep 1; b=$((-$(cat $B/current_now)/1000)); echo none > /sys/power/pm_test
 log "held at $N rc=$rc current right after: $a $b charger $c | $(dmesg | sed "1,/$M/d" | grep -oE "suspend debug: W.*|abox_poweroff|SError.*|Oops.*" | tr '\n' ' ')"; done
