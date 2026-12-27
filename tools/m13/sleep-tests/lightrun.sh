#!/bin/bash
# lightrun.sh N: starts light.sh N on the phone, prints the result; says so if the phone restarts instead
SP=/tmp/claude-1001/s/794689561103/scratchpad; N=$1; O=/home/phablet/.a50cam
u0=$(timeout 8 bash $SP/p.sh -n 'cut -d. -f1 /proc/uptime' 2>/dev/null)
timeout 10 bash $SP/p.sh "cat > $O/light.sh; rm -f $O/light-$N.txt" < $SP/light.sh 2>/dev/null
timeout 10 bash $SP/p.sh -n "systemctl reset-failed a50-light 2>/dev/null; systemd-run --quiet --unit=a50-light sh $O/light.sh $N; echo started" 2>/dev/null; s=$SECONDS
while [ $((SECONDS-s)) -lt 150 ]; do sleep 3
  lsusb | grep -q 04e8:685d && { echo "LIGHT $N: Download mode after $((SECONDS-s)) s"; exit 1; }
  r=$(timeout 6 bash $SP/p.sh -n "cut -d. -f1 /proc/uptime; cat $O/light-$N.txt" 2>/dev/null) || continue
  u=$(head -1 <<< "$r"); [ "$u" -ge "$u0" ] || { echo "LIGHT $N: the phone restarted, $((SECONDS-s)) s after the start"; tail -n +2 <<< "$r"; timeout 10 bash $SP/p.sh "python3 -I -" < $SP/readmark.py 2>/dev/null; exit 1; }
  grep -q "^== end" <<< "$r" && { tail -n +2 <<< "$r"; grep -q "returned 0" <<< "$r" && echo "LIGHT $N: slept and came back" || echo "LIGHT $N: came back without sleeping"; exit 0; }
done; echo "LIGHT $N: no answer for 150 s"; exit 1
