# floor with the internal storage always on / allowed to sleep when idle; works from RAM
B=/sys/class/power_supply/battery; O=/run/a50-ufs.txt; U=/sys/bus/platform/devices/13520000.ufs; echo "$(uname -r) up $(cut -d. -f1 /proc/uptime)" > $O
log() { echo "$*" >> $O; }
LU=$(ls -d $U/host0/target0:0:0/0:0:0:*)
T=/sys/bus/platform/drivers/sm5713-torch; TN=13840000.i2c:pmic@49:torch
trap 'for d in $LU; do echo on > $d/power/control; done; python3 -I /run/chg.py on >> $O; log "faults $(dmesg | grep -cE "SError|Unhandled fault|Oops:|ufshcd.*(err|fail|timed|timeout)")"; log END; cp $O /userdata/; sync' EXIT
off() { n=0; for i in $(seq 40); do [ $((i%8)) = 3 ] && gdbus call --system --dest com.canonical.Unity.Screen --object-path /com/canonical/Unity/Screen --method com.canonical.Unity.Screen.setScreenPowerMode off 0 >/dev/null; if [ "$(cat /sys/class/graphics/fb0/blank)" = 4 ]; then n=$((n+1)); else n=0; fi; [ $n -ge 3 ] && break; sleep 1; done; }
m() { a=$(cat $U/power/runtime_suspended_time); s=; for i in 1 2 3 4; do sleep 3; s="$s $((-$(cat $B/current_now)/1000))"; done; log "$1 blank=$(cat /sys/class/graphics/fb0/blank) storage asleep $(($(cat $U/power/runtime_suspended_time)-a)) of 12000 ms :$s"; }
on() { for d in $LU; do echo on > $d/power/control; done; }
auto() { for d in $LU; do echo 500 > $d/power/autosuspend_delay_ms; echo auto > $d/power/control; done; }
sync; python3 -I /run/chg.py off >> $O; off; sleep 12; off
auto; sleep 5; m "may sleep"; on; sleep 5; m "always on"; auto; sleep 5; m "may sleep"
