#!/bin/bash
# cyc.sh NAME COUNT [ALARM]: COUNT full sleeps in the everyday state (Wi-Fi, modem, sensors running), one line each; stops at the first failure
SP=/tmp/claude-1001/s/794689561103/scratchpad; N=$1; A=${3:-6}
for i in $(seq 1 25); do timeout 5 bash $SP/p.sh -n '[ $(cut -d. -f1 /proc/uptime) -gt 45 ]' 2>/dev/null && break; sleep 2; done
timeout 50 bash $SP/p.sh "sh -s" < $SP/normal.sh; bash $SP/mk.sh load | tail -1
for c in $(seq 1 $2); do
  up=$(timeout 6 bash $SP/p.sh -n 'cut -d. -f1 /proc/uptime'); PAD=0; [ "$up" -lt 100 ] && PAD=105
  bash $SP/mk.sh arm >/dev/null; timeout 100 bash $SP/realn.sh $N-$c $PAD $((A+6)) $A 1 0 15 2 dg > $SP/pd/$N-$c-out.txt; R=$(grep -E "^REAL" $SP/pd/$N-$c-out.txt | cut -c1-70)
  echo "$c: ${R:-no answer} | $(grep -oE 'clock advanced [0-9]+ s' $SP/pd/$N-$c-out.txt) | $(timeout 8 bash $SP/p.sh -n 'dmesg | grep "Resume caused" | tail -1 | sed "s/.*by //"; echo "wlan $(cat /sys/class/net/wlan0/operstate) io-errors $(dmesg | grep -c "I/O error") faults $(dmesg | grep -cE "SError|Unable to handle|Internal error|Oops")"' | tr '\n' ' ')"
  grep -q "slept and came back" <<< "$R" || { bash $SP/mk.sh show > $SP/pd/$N-$c-marks.txt; head -1 $SP/pd/$N-$c-marks.txt; echo "STOPPED"; break; }
done; echo "CYC end"
