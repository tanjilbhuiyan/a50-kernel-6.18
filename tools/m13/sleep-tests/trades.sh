#!/bin/bash
# trace.sh NAME LO HI PAD MS WDT S1 S2 S4 [ALARM]: a light=3 sleep with part of the core group, sequencer states S1 S2 S4 reported
# to the APM log, timer wake after MS ms, watchdog count WDT; then the log of that run (live if the phone came back)
SP=/tmp/claude-1001/s/794689561103/scratchpad; N=$1; O=$SP/pd/trace-$N
for i in $(seq 1 30); do timeout 5 bash $SP/p.sh -n '[ $(cut -d. -f1 /proc/uptime) -gt 42 ]' 2>/dev/null && break; sleep 2; done
timeout 15 bash $SP/p.sh -n "systemctl stop sensorfwd; sleep 1; systemctl is-active sensorfwd" 2>/dev/null
timeout 10 bash $SP/p.sh "cat > /run/apmarm.py; echo ${GUARD:-} > /run/a50-apmwdt; [ -n '${GUARD:-}' ] || rm -f /run/a50-apmwdt" < $SP/apmarm.py 2>/dev/null
timeout 10 bash $SP/p.sh "cat > /run/pad.py" < $SP/pad.py 2>/dev/null
timeout 8 bash $SP/p.sh -n "P=/sys/module/exynos9610_sleep/parameters; echo 0 > /sys/class/rtc/rtc0/wakealarm; rm -f /run/a50-alarm; [ -z '${10}' ] || echo ${10} > /run/a50-alarm; echo $4 > /run/a50-pad; echo $5 > \$P/light_ms; echo $6 > \$P/light_wdt; echo $(($7)),$(($8)),$(($9)) > \$P/light_soc_states; echo $(($2)) > \$P/light_lo; echo $(($3)) > \$P/light_hi; echo ${G:-1} > \$P/light_groups; echo ${SKIP:-0} > \$P/light_skip; echo \"states \$(cat \$P/light_soc_states) wdt \$(cat \$P/light_wdt)\"" 2>/dev/null || { echo "settings failed"; exit 1; }
bash $SP/lightrun.sh 3 > $O.txt; grep -hE "LIGHT|log position|returned|WAKEUP_STAT|sequencer" $O.txt | cut -c1-170
if grep -q "came back$" $O.txt; then
  timeout 25 bash $SP/p.sh "python3 -I -c \"\$(cat)\"" < $SP/apmdump.py > $O.raw 2>/dev/null; python3 -I $SP/apmlog.py $O.raw > $O.log
else bash $SP/apmget.sh $O.apml > $O.log; fi
python3 -I $SP/seq.py $O.log
