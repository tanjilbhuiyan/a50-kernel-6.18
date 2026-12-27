#!/bin/bash
# realg.sh NAME PAD GUARD [realrun arguments]: one full sleep with the APM watchdog as guard, then the log which it left
SP=/tmp/claude-1001/s/794689561103/scratchpad; N=$1; PAD=$2; GU=$3; shift 3; O=$SP/pd/real-$N
for i in $(seq 1 30); do timeout 5 bash $SP/p.sh -n '[ $(cut -d. -f1 /proc/uptime) -gt 42 ]' 2>/dev/null && break; sleep 2; done
for f in quiet.sh pad.py apmarm.py; do timeout 10 bash $SP/p.sh "cat > /run/$f" < $SP/$f 2>/dev/null; done
timeout 25 bash $SP/p.sh -n "sh /run/quiet.sh; echo $PAD > /run/a50-pad; echo $GU > /run/a50-apmwdt; P=/sys/module/exynos9610_sleep/parameters; echo 0 > \$P/light_groups; echo 0,0,0 > \$P/light_soc_states; echo \"\$PRE\"; $PRE" 2>/dev/null | tail -2
bash $SP/realrun.sh "$@" > $O.txt; grep -hE "^REAL|log position|APM guard|rc=|PSCI|WAKEUP_STAT|cpu-return|SError|timed out|cpus|x10" $O.txt | cut -c1-170
if grep -q "restarted" $O.txt; then bash $SP/apmget.sh $O.apml > $O.log
elif grep -q "came back$" $O.txt; then timeout 25 bash $SP/p.sh "python3 -I -c \"\$(cat)\"" < $SP/apmdump.py > $O.raw 2>/dev/null; python3 -I $SP/apmlog.py $O.raw > $O.log; fi
[ -s $O.log ] && { python3 -I $SP/seq.py $O.log; awk '/^ *[0-9]+<? +id/ && $1+0>=189' $O.log | cut -c1-60 | sed 's/idx  0 //;s/lvl 1 //' | paste - - - -; }
