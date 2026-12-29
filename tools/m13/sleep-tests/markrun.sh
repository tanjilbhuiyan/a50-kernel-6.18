#!/bin/bash
# markrun.sh NAME LO HI GROUP: stk.sh with the progress marks of apmmark.S in the clock chip; prints them after the sleep or the restart
SP=/tmp/claude-1001/s/794689561103/scratchpad
for i in $(seq 1 30); do timeout 5 bash $SP/p.sh -n '[ $(cut -d. -f1 /proc/uptime) -gt 42 ]' 2>/dev/null && break; sleep 2; done
echo "before: $(bash $SP/mk.sh show 2>/dev/null | head -1)"
bash $SP/mk.sh load 2>&1 | tee $SP/pd/load-$1.txt; grep -q "16 hooks" $SP/pd/load-$1.txt || { echo "routine not loaded, test not run"; exit 1; }
bash $SP/mk.sh arm $ARM 2>/dev/null || { echo "marks not armed, test not run"; exit 1; }
echo ${PAD:-105} > $SP/pd/pad-$1 
PAD=${PAD:-105} bash $SP/stk.sh "$@" 2>&1 | grep -E "LIGHT|returned|sequencer events|reset reg|log position|not " | cut -c1-300
for i in $(seq 1 30); do timeout 5 bash $SP/p.sh -n true 2>/dev/null && break; sleep 2; done
bash $SP/mk.sh show 2>/dev/null
