#!/bin/bash
# split.sh NAME WHAT...: one full 6 s sleep for each WHAT (none, modem, wifi, sensors), one line each; goes on after a failure
SP=/tmp/claude-1001/s/794689561103/scratchpad; N=$1; shift
for w in "$@"; do
  for i in $(seq 1 30); do timeout 5 bash $SP/p.sh -n '[ $(cut -d. -f1 /proc/uptime) -gt 45 ]' 2>/dev/null && break; sleep 2; done
  up=$(timeout 6 bash $SP/p.sh -n 'cut -d. -f1 /proc/uptime'); P=0; [ "${up:-0}" -lt 100 ] && P=105
  PAD=$P bash $SP/onlyrun.sh $N-$w $w > $SP/pd/$N-$w-run.txt 2>&1
  echo "$w: $(grep -E '^only' $SP/pd/$N-$w-run.txt) | $(grep -E '^REAL' $SP/pd/$N-$w-out.txt | cut -c1-60) | $(grep -oE 'clock advanced [0-9]+ s' $SP/pd/$N-$w-out.txt) | $(grep -E '^marks' $SP/pd/$N-$w-run.txt) | $(timeout 8 bash $SP/p.sh -n 'dmesg | grep "Resume caused" | tail -1 | sed "s/.*by //"')"
done; echo "SPLIT end"
