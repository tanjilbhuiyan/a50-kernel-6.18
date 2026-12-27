#!/bin/bash
# catch.sh NAME: waits for the phone after a restart by hand, then saves and decodes the log of the last run
SP=/tmp/claude-1001/s/794689561103/scratchpad; O=$SP/pd/$1; s=$SECONDS
until timeout 6 bash $SP/p.sh -n 'dmesg | grep A50APML | sed "s/.*A50APML //"' > $O.apml 2>/dev/null && [ $(wc -l < $O.apml) -gt 200 ]; do [ $((SECONDS-s)) -lt 3400 ] || { echo "phone not back"; exit 1; }; sleep 3; done
python3 -I $SP/apml.py $O.apml 250 > $O.log; timeout 10 bash $SP/p.sh "python3 -I -" < $SP/readmark.py > $O.marks 2>/dev/null
timeout 10 bash $SP/p.sh -n 'cat /home/phablet/.a50cam/real.txt; dmesg | grep -iE "reset_reason|RST_STAT" | head -4 | cut -c1-150; echo "up $(cut -d. -f1 /proc/uptime)"' 2>/dev/null
cat $O.marks; python3 -I $SP/seq.py $O.log; echo "== surviving part"; awk '/^ *[0-9]+ id/ && $1>=189' $O.log | cut -c1-60 | sed 's/idx  0 //' | paste - - - -
