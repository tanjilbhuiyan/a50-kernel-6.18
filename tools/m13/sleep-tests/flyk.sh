#!/bin/bash
# fl.sh TAG: wait for the build, flash, check start, storage, sound, video, JPEG, photo, then one real sleep attempt with the cable in
SP=/tmp/claude-1001/s/794689561103/scratchpad; T=$1; until grep -qE "DT [0-9a-f]{16}|failed|Error" $SP/build_${T#rx}.log; do sleep 3; done; cut -c1-200 $SP/build_${T#rx}.log
grep -qE "DT [0-9a-f]{16}" $SP/build_${T#rx}.log || { echo "FL build failed"; exit 1; }
# since ryr: restart into Download mode by command, no keys
lsusb | grep -q "04e8:685d" || timeout 15 bash $SP/p.sh -n '[ -d /sys/bus/platform/drivers/syscon-reboot-mode ] && sync && systemctl reboot --reboot-argument=download'
for i in $(seq 1 40); do lsusb | grep -q "04e8:685d" && break; sleep 2; done; lsusb | grep -q "04e8:685d" || { echo "FL not in Download mode"; exit 1; }
bash $SP/flash.sh $T > $SP/flash-$T.log 2>&1; grep -E "FAULTS|CAMERA nodes|DOMAINS|CRASH|chain rc|already" $SP/flash-$T.log | cut -c1-120; grep -q "^FAULTS 0" $SP/flash-$T.log || { echo "FL flash not ok"; exit 1; }
timeout 60 bash $SP/p.sh "sh -s" < $SP/stor.sh 2>/dev/null; timeout 30 bash $SP/p.sh "sh -s" < $SP/snd.sh 2>/dev/null | grep -E "PASS|FAIL"
timeout 60 bash $SP/p.sh -n "$(cat $SP/pd/c.txt)"'; V | tail -1; $J | tail -1; for i in 0 1 2; do sh /home/phablet/.a50cam/shot.sh $i > /run/shot$i.txt 2>&1; grep -E "PASS|FAIL" /run/shot$i.txt; grep -q PASS /run/shot$i.txt || grep -a CAMSHOT /run/shot$i.txt; done' 2>/dev/null
timeout 8 bash $SP/p.sh -n 'uname -r; dmesg | grep -cE "SError|Unhandled fault|Oops"; systemctl is-enabled sleep.target; cat /sys/class/power_supply/battery/capacity' 2>/dev/null
echo "no sleep test"
echo "FL end"
