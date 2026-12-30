#!/bin/bash
# plain.sh NAME WHAT [COUNT]: everyday state, only WHAT on ("all": everything), full sleeps of 6 s WITHOUT marks in the clock chip (needs a fresh start)
SP=/tmp/claude-1001/s/794689561103/scratchpad; N=$1
for i in $(seq 1 30); do timeout 5 bash $SP/p.sh -n '[ $(cut -d. -f1 /proc/uptime) -gt 45 ]' 2>/dev/null && break; sleep 2; done
[ "$(timeout 8 bash $SP/p.sh -n 'cat /run/a50-marks /run/apmmark* 2>/dev/null')" ] && { echo "marks are loaded, restart first"; exit 1; }
timeout 50 bash $SP/p.sh "sh -s" < $SP/normal.sh; [ "$2" = all ] || timeout 12 bash $SP/p.sh "sh -s $2" < $SP/only.sh
for c in $(seq 1 ${3:-1}); do up=$(timeout 6 bash $SP/p.sh -n 'cut -d. -f1 /proc/uptime'); P=0; [ "${up:-0}" -lt 100 ] && P=105
  timeout 100 bash $SP/realn.sh $N-$c ${PAD:-$P} 12 6 1 0 15 2 dg > $SP/pd/$N-$c-out.txt; R=$(grep -E '^REAL' $SP/pd/$N-$c-out.txt | cut -c1-60)
  echo "$c: ${R:-no answer} | $(grep -oE 'clock advanced [0-9]+ s' $SP/pd/$N-$c-out.txt) | $(grep -oE 'guard off.*' $SP/pd/$N-$c-out.txt) | $(timeout 8 bash $SP/p.sh -n 'dmesg | grep "Resume caused" | tail -1 | sed "s/.*by //"')"
  grep -q "came back$" <<< "$R" || break; done; echo "PLAIN end"
