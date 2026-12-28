# clean repeat: only CPU cores off, battery only with the cable in, screen must be off
B=/sys/class/power_supply/battery; O=/userdata/a50-cores.txt; echo "$(uname -r) up $(cut -d. -f1 /proc/uptime)" > $O
log() { echo "$*" >> $O; }
on() { for c in 1 2 3 4 5 6 7; do echo 1 > /sys/devices/system/cpu/cpu$c/online 2>/dev/null; done; }
irq() { grep -i mip4 /proc/interrupts | awk '{t=0;for(i=2;i<=9;i++)t+=$i;print t}'; }
m() { a=$(irq); s=; for i in 1 2 3 4 5; do sleep 3; s="$s $((-$(cat $B/current_now)/1000))"; done; log "$1 blank=$(cat /sys/class/graphics/fb0/blank) touch-irq=$(($(irq)-a)) cpus=$(cat /sys/devices/system/cpu/online) :$s"; }
trap 'on; python3 -I /run/chg.py on >> $O; log "faults $(dmesg | grep -cE "SError|Unhandled fault|Oops:") cpus $(cat /sys/devices/system/cpu/online)"; log END' EXIT
python3 -I /run/chg.py off >> $O
# the change looks like an unplugged cable and lights the screen: wait until it is off for 4 s
n=0; for i in $(seq 40); do [ $((i%8)) = 3 ] && gdbus call --system --dest com.canonical.Unity.Screen --object-path /com/canonical/Unity/Screen --method com.canonical.Unity.Screen.setScreenPowerMode off 0 >/dev/null; if [ "$(cat /sys/class/graphics/fb0/blank)" = 4 ]; then n=$((n+1)); else n=0; fi; [ $n -ge 4 ] && break; sleep 1; done
log "screen off after $i s"; m normal
for c in 7 6 5 4; do echo 0 > /sys/devices/system/cpu/cpu$c/online; done; sleep 2; m "big off"
for c in 3 2 1; do echo 0 > /sys/devices/system/cpu/cpu$c/online; done; sleep 2; m "only cpu0"
on; sleep 2; m normal
