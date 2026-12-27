#!/bin/bash
# realrun.sh ALARM USB_ON PD_OFF DVFS PMIC LPM: starts real.sh, waits, says whether the phone came back, restarted or stays dark
SP=/tmp/claude-1001/s/794689561103/scratchpad; O=/home/phablet/.a50cam
timeout 8 bash $SP/p.sh "cat > $O/lpmset.sh" < $SP/lpmset.sh 2>/dev/null; timeout 8 bash $SP/p.sh "cat > $O/real.sh; rm -f $O/real.txt" < $SP/real.sh 2>/dev/null
u0=$(timeout 8 bash $SP/p.sh -n 'cut -d. -f1 /proc/uptime' 2>/dev/null); [ -n "$u0" ] || { echo "phone does not answer"; exit 1; }
timeout 8 bash $SP/p.sh -n "systemctl reset-failed a50-real 2>/dev/null; systemd-run --quiet --unit=a50-real sh $O/real.sh $*; echo started" 2>/dev/null; s=$SECONDS
while [ $((SECONDS-s)) -lt 140 ]; do sleep 3
  lsusb | grep -q 04e8:685d && { echo "REAL: Download mode after $((SECONDS-s)) s"; exit 1; }
  r=$(timeout 6 bash $SP/p.sh -n "cut -d. -f1 /proc/uptime; cat $O/real.txt" 2>/dev/null) || continue
  u=$(head -1 <<< "$r"); [ "$u" -ge "$u0" ] || { echo "REAL: the phone restarted, $((SECONDS-s)) s after the start"; tail -n +2 <<< "$r"; timeout 10 bash $SP/p.sh "python3 -I -" < $SP/readmark.py 2>/dev/null; exit 1; }
  grep -q "^== end" <<< "$r" && { tail -n +2 <<< "$r"; grep -q "SYS_SLEEP returned 0" <<< "$r" && echo "REAL: slept and came back" || echo "REAL: came back without sleeping"; exit 0; }
done; echo "REAL: no answer for 140 s"; exit 1
