#!/bin/bash
# onlyrun.sh NAME WHAT: everyday state, then only WHAT on, one full sleep of 6 s; short verdict (about 70 s)
SP=/tmp/claude-1001/s/794689561103/scratchpad; N=$1
for i in $(seq 1 20); do timeout 5 bash $SP/p.sh -n '[ $(cut -d. -f1 /proc/uptime) -gt 45 ]' 2>/dev/null && break; sleep 2; done
timeout 50 bash $SP/p.sh "sh -s" < $SP/normal.sh; timeout 12 bash $SP/p.sh "sh -s $2" < $SP/only.sh
[ "$(timeout 8 bash $SP/p.sh -n 'cat /run/a50-marks 2>/dev/null')" ] || { bash $SP/mk.sh load | tail -1; timeout 5 bash $SP/p.sh -n 'echo 1 > /run/a50-marks'; }
bash $SP/mk.sh arm >/dev/null; timeout 70 bash $SP/realn.sh $N ${PAD:-0} $((${A:-6}+6)) ${A:-6} ${U:-1} 0 15 2 dg > $SP/pd/$N-out.txt; grep -E "^REAL|rc=" $SP/pd/$N-out.txt | cut -c1-120; bash $SP/mk.sh show > $SP/pd/$N-marks.txt; head -1 $SP/pd/$N-marks.txt; echo "chip up $(grep -c 'state 8[24] (up)' $SP/pd/$N-marks.txt)/2, CPU0 rang $(grep -c 'CPU0 rang' $SP/pd/$N-marks.txt)"
