#!/bin/bash
# combo.sh NAME LO HI GROUP [GUARD], SKIP=0x..,0x.. leaves offsets out: one light=3 sleep with these registers, clock alarm 6 s, APM watchdog guard 10 s; which watchdog fired
SP=/tmp/claude-1001/s/794689561103/scratchpad; echo "### $1 ($2-$3, group $4, without ${SKIP:-nothing})"
GUARD=${5:-10} G=$4 timeout 200 bash $SP/trades.sh $1 $2 $3 ${PAD:-228} 60000 20000 0x8000 0x8000 0x14 6 | grep -vE "^states|inactive|log position" | sed 's/exynos9610-sleep: //;s/, entry mark.*//;s/ STAT2.*//' | cut -c1-900
grep -h "APM guard off" $SP/pd/trace-$1.txt; timeout 6 bash $SP/p.sh -n 'echo "reset register $(busybox devmem 0x11860404), up $(cut -d. -f1 /proc/uptime)"' 2>/dev/null || { lsusb | grep -E "1209|04e8" || echo "NOT ON USB"; }
