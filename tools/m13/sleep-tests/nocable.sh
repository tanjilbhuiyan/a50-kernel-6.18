#!/bin/bash
# nocable.sh NAME WHAT [ARGS of real.sh]: like fresh.sh + plain.sh (restart, only WHAT on, guard, a sleep), but it starts by itself 10 s
# after the cable is out (up to 60 min) and repeats, up to 12 times, until the memory was really off (mifdn_count of the APM, 0x0203ff98). Afterwards plug in and run: nocable-get.sh NAME
# env GUARD (seconds, must be longer than the alarm), NEED memory-offs make one good sleep, stop after GOOD good sleeps. The way into the sleep
# takes 5.4 s: alarm 6 is only 0.5 s of sleep (one memory-off, 2026-12-31 nc3). For several: NEED=2 GOOD=3 GUARD=20 nocable.sh NAME wifi 14 0 0 15 2 dg
SP=/tmp/claude-1001/s/794689561103/scratchpad; N=$1 W=$2; shift 2; A=${*:-6 0 0 15 2 dg}; O=/home/phablet/.a50cam
b=$(timeout 6 bash $SP/p.sh -n 'cat /proc/sys/kernel/random/boot_id; sync; setsid sh -c "sleep 1; systemctl reboot" >/dev/null 2>&1 < /dev/null &' | head -1)
for i in $(seq 40); do sleep 2; n=$(timeout 5 bash $SP/p.sh -n 'cat /proc/sys/kernel/random/boot_id' 2>/dev/null); [ -n "$n" ] && [ "$n" != "$b" ] && break; done
for i in $(seq 30); do timeout 5 bash $SP/p.sh -n '[ $(cut -d. -f1 /proc/uptime) -gt 45 ]' 2>/dev/null && break; sleep 2; done
timeout 50 bash $SP/p.sh "sh -s" < $SP/normal.sh; [ "$W" = all ] || timeout 12 bash $SP/p.sh "sh -s $W" < $SP/only.sh
for f in pad.py apmarm.py; do timeout 8 bash $SP/p.sh "cat > /run/$f" < $SP/$f; done
for f in lpmset.sh real.sh; do timeout 8 bash $SP/p.sh "cat > $O/$f" < $SP/$f; done
timeout 15 bash $SP/p.sh "cat > /run/nocable.sh; rm -f $O/real.txt $O/tries.txt; echo ${PAD:-165} > /run/a50-pad; echo ${GUARD:-12} > /run/a50-apmwdt; echo ${NEED:-1} ${GOOD:-1} > /run/a50-need; cd /sys/module/exynos9610_sleep/parameters; echo 0 > light_groups; echo 0,0,0 > light_soc_states; systemd-run --quiet --unit=a50-nocable sh /run/nocable.sh $A; sleep 1; systemctl is-active a50-nocable" <<'S'
i=0; while [ $i -lt 1800 ]; do c=0; for f in ac usb; do [ "$(cat /sys/class/power_supply/$f/online)" = 0 ] || c=1; done; [ $c = 0 ] && break; i=$((i + 1)); sleep 2; done
[ $c = 0 ] || exit 1; sleep 10; R=/home/phablet/.a50cam/real.txt T=/home/phablet/.a50cam/tries.txt; : > $T; n=0; g=0; read -r need good < /run/a50-need
while [ $n -lt 12 ]; do n=$((n + 1)); m0=$(busybox devmem 0x0203ff98); echo "try $n start, up $(cut -d. -f1 /proc/uptime) memory-off count $m0" >> $T; sync
  sh /home/phablet/.a50cam/real.sh "$@"; m1=$(busybox devmem 0x0203ff98)
  echo "try $n back, $(grep -oE 'clock advanced [0-9]+ s' $R) count $m1 $(grep -E 'Resume caused|wakeup source' $R | tail -1 | sed 's/.*sleep: //;s/^.*] //' | cut -c1-60) cable $(cat /sys/class/power_supply/ac/online)$(cat /sys/class/power_supply/usb/online)" >> $T; sync
  [ $((m1 - m0)) -lt $need ] || g=$((g + 1)); [ $g -lt $good ] || break; [ "$(cat /sys/class/power_supply/ac/online)$(cat /sys/class/power_supply/usb/online)" = 00 ] || break; sleep 4; done
S
echo "NOCABLE armed"
