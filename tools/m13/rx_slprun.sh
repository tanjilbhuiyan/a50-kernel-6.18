#!/bin/bash
# slprun.sh LEVEL: starts slp.sh on the phone, waits for the end line, prints the report
SP=/tmp/claude-1001/s/794689561103/scratchpad; L=$1
timeout 10 bash $SP/p.sh 'cat > /home/phablet/.a50cam/slp.sh; rm -f /home/phablet/.a50cam/slp-'$L'.txt' < $SP/slp.sh 2>/dev/null
timeout 10 bash $SP/p.sh -n "systemctl reset-failed a50-slp 2>/dev/null; systemd-run --quiet --unit=a50-slp sh /home/phablet/.a50cam/slp.sh $L ${2:-1}; echo started" 2>/dev/null
for i in $(seq 1 20); do sleep 3; timeout 6 bash $SP/p.sh -n "grep -q '^== end' /home/phablet/.a50cam/slp-$L.txt" 2>/dev/null && { timeout 8 bash $SP/p.sh -n "cat /home/phablet/.a50cam/slp-$L.txt" 2>/dev/null | tee $SP/pd/slp-$L.txt; timeout 25 bash $SP/p.sh "sh -s" < $SP/snd.sh 2>/dev/null | tee -a $SP/pd/slp-$L.txt; exit 0; }; done
echo "NO RESULT after 60 s"; lsusb | grep -E "04e8|1209" | cut -c1-60; exit 1
