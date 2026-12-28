#!/bin/bash
# [PATCH='call w1 ...'] callrun.sh NAME LO HI GROUP: stk.sh with apmpatch.py in place, then the plug-in lines of the APM log with their callers
SP=/tmp/claude-1001/s/794689561103/scratchpad
for i in $(seq 1 30); do timeout 5 bash $SP/p.sh -n '[ $(cut -d. -f1 /proc/uptime) -gt 42 ]' 2>/dev/null && break; sleep 2; done
timeout 10 bash $SP/p.sh "cat > /run/apmpatch.py" < $SP/apmpatch.py 2>/dev/null; timeout 8 bash $SP/p.sh -n "python3 -I /run/apmpatch.py ${PATCH:-call}" 2>&1 | tee $SP/pd/call-$1.txt; [ "$(grep -c " ok$" $SP/pd/call-$1.txt)" = "$(wc -w <<< "${PATCH:-call}")" ] || { echo "not changed, test not run"; exit 1; }
bash $SP/stk.sh "$@"; echo "callers (log line, value):"; grep -E "0000(bcb7|bdff|be49|[0-9a-f]{4})$" $SP/pd/trace-$1.log | grep -iE "plg|pl" | tail -14
