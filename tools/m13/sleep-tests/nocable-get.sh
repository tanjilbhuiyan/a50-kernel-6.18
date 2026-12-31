#!/bin/bash
# nocable-get.sh NAME: result of nocable.sh after the cable is back: came back or restarted, and the APM events (after a guard restart from the kernel start)
SP=/tmp/claude-1001/s/794689561103/scratchpad; N=$1; O=$SP/pd/nc-$N
timeout 10 bash $SP/p.sh -n 'echo "up $(cut -d. -f1 /proc/uptime)"; systemctl is-active a50-nocable; echo "== tries"; cat /home/phablet/.a50cam/tries.txt; echo "== last"; cat /home/phablet/.a50cam/real.txt' > $O.txt; cut -c1-170 $O.txt | grep -vE "A50SLP|A50CMU" | head -24
bash $SP/apmget.sh $O.apml > $O.log; awk '$1>=189 && /id/' $O.log | sort -k1n -u | awk '{print $1":"$7"="$8"="$9}' | grep -v acpm_reg | paste -sd' ' | cut -c1-2600
