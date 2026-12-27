#!/bin/bash
# probe.sh TAG: flash TAG once built, then run dry run core with stage 3 (asks the blocks to switch off, ends in a restart) and read the saved log
SP=/tmp/claude-1001/s/794689561103/scratchpad; T=$1; umask 077
until grep -qE "DT [0-9a-f]{16}|failed|Error" $SP/build_${T#rx}.log; do sleep 3; done; cut -c1-200 $SP/build_${T#rx}.log
grep -qE "DT [0-9a-f]{16}" $SP/build_${T#rx}.log || { echo "PROBE build failed"; exit 1; }
bash $SP/flash.sh $T > $SP/flash-$T.log 2>&1; grep -E "FAULTS|CAMERA nodes|DOMAINS|CRASH|chain rc|already" $SP/flash-$T.log | cut -c1-120
grep -q "^FAULTS 0" $SP/flash-$T.log || { echo "PROBE flash not ok"; exit 1; }
timeout 10 bash $SP/p.sh 'cat > /home/phablet/.a50cam/slp.sh' < $SP/slp.sh 2>/dev/null
timeout 50 bash $SP/p.sh "N=0x200000 python3 -I -c \"\$(cat)\"" < $SP/readdump.py > $SP/pd/$T-before.txt 2>/dev/null; echo "none" >> $SP/pd/$T-before.txt; echo "exynos9610-sleep: probe none" >> $SP/pd/$T-before.txt
timeout 10 bash $SP/p.sh -n 'sync; systemd-run --quiet --unit=a50-slp sh /home/phablet/.a50cam/slp.sh core 3; echo probe started up $(cut -d. -f1 /proc/uptime)' 2>/dev/null
sleep 25; for i in $(seq 1 40); do u=$(timeout 5 bash $SP/p.sh -n 'cut -d. -f1 /proc/uptime' 2>/dev/null); [ -n "$u" ] && [ "$u" -lt 60 ] && break; sleep 3; done; echo "back, up ${u:-?}"
timeout 50 bash $SP/p.sh "N=0x200000 python3 -I -c \"\$(cat)\"" < $SP/readdump.py > $SP/pd/$T-probe.txt 2>/dev/null
grep -aE "exynos9610-sleep: probe" $SP/pd/$T-probe.txt | cut -c1-120 | sort -u > $SP/pd/$T-new.txt; grep -avxFf <(grep -haE "exynos9610-sleep: probe" $SP/pd/$T-before.txt | cut -c1-120 | sort -u) $SP/pd/$T-new.txt; echo "PROBE end"
