#!/bin/bash
# apmget.sh OUT: saves the log which the last run left (printed at kernel start) and decodes it
SP=/tmp/claude-1001/s/794689561103/scratchpad
for i in $(seq 1 25); do timeout 6 bash $SP/p.sh -n 'dmesg | grep A50APML | sed "s/.*A50APML //"' > $1 2>/dev/null; [ $(wc -l < $1) -gt 200 ] && break; sleep 3; done; python3 -I $SP/apml.py $1 250
