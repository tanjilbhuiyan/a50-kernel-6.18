#!/bin/bash
# stk.sh NAME LO HI GROUP [GUARD]: combp.sh with stock's supply waiting times and DVFS tables + sleep message; stops if they are not in place
SP=/tmp/claude-1001/s/794689561103/scratchpad
for i in $(seq 1 30); do timeout 5 bash $SP/p.sh -n '[ $(cut -d. -f1 /proc/uptime) -gt 42 ]' 2>/dev/null && break; sleep 2; done
timeout 10 bash $SP/p.sh "cat > /run/lpmset.sh" < $SP/lpmset.sh 2>/dev/null
r=$(timeout 10 bash $SP/p.sh -n 'sh /run/lpmset.sh d > /dev/null; echo 15 > /run/a50-dvfs; echo "$(busybox devmem 0x1186361c) $(busybox devmem 0x1186363c) $(busybox devmem 0x1186365c) dvfs $(cat /run/a50-dvfs)"' 2>/dev/null)
[ "$r" = "0xFFF01200 0xFFF01200 0xFFF00900 dvfs 15" ] || { echo "stock settings not in place: '$r', test not run"; exit 1; }
echo "stock settings in place: $r"; bash $SP/combp.sh "$@"; grep -h "log position" $SP/pd/trace-$1.txt
timeout 8 bash $SP/p.sh -n 'dmesg | grep -E "sequencer trace|dvfs|DVFS|tables" | tail -5 | cut -c1-170' 2>/dev/null
