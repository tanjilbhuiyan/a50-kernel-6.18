# current during "only the processor off" (light 1) and "whole-chip idle" (light 2), battery only with the cable in; $1 = list, $2 = ms
B=/sys/class/power_supply/battery; P=/sys/module/exynos9610_sleep/parameters; O=/userdata/a50-sicd.txt; echo "$(uname -r) up $(cut -d. -f1 /proc/uptime) list $1 ms $2" > $O
log() { echo "$*" >> $O; sync $O; }
I=$(busybox devmem 0x1186080c)
T="/sys/bus/platform/drivers/sm5713-torch/13840000.i2c:pmic@49:torch"; TD=$(dirname $T); TN=$(basename $T); log "flash light driver $T"; [ -n "$TN" ] && echo $TN > $TD/unbind
trap '[ -e $TD/$TN ] || echo $TN > $TD/bind; echo 0 > $P/light; echo 3000 > $P/light_ms; busybox devmem 0x1186080c 32 $I; python3 -I /run/chg.py on >> $O; log "faults $(dmesg | grep -cE "SError|Unhandled fault|Oops:") cpus $(cat /sys/devices/system/cpu/online)"; log END' EXIT
python3 -I /run/chg.py off >> $O
off() { n=0; for i in $(seq 40); do [ $((i%8)) = 3 ] && gdbus call --system --dest com.canonical.Unity.Screen --object-path /com/canonical/Unity/Screen --method com.canonical.Unity.Screen.setScreenPowerMode off 0 >/dev/null; if [ "$(cat /sys/class/graphics/fb0/blank)" = 4 ]; then n=$((n+1)); else n=0; fi; [ $n -ge 3 ] && break; sleep 1; done; }
echo 2 > $P/stage; echo 0 > $P/dvfs_steps; echo 0 > $P/pd_off; echo N > $P/wdt_through_sleep; echo none > /sys/power/pm_test; echo $2 > $P/light_ms
off; sleep 3; s=; for i in 1 2 3; do s="$s $((-$(cat $B/current_now)/1000))"; sleep 3; done; log "awake, screen off:$s"
for N in $1; do off; M="sicd-$N-$(cut -d' ' -f1 /proc/uptime)"; echo "$M" > /dev/kmsg; log "to light $N"; echo $N > $P/light
 echo mem > /sys/power/state 2>> $O; rc=$?; a=$((-$(cat $B/current_now)/1000)); c=$(python3 -I /run/chg.py read | cut -c1-14); sleep 1; b=$((-$(cat $B/current_now)/1000)); busybox devmem 0x1186080c 32 $I; echo 0 > $P/light
 log "light $N rc=$rc current right after: $a $b charger $c | $(dmesg | sed "1,/$M/d" | grep -oE "light [0-9] returned.*|before light call: hw.*|WAKEUP_STAT=0x[0-9a-f]*|SError.*|Oops.*" | head -7 | tr '\n' ' ')"; done
