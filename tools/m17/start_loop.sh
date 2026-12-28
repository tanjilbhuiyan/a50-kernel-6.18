#!/bin/bash
# startloop.sh N OUTDIR: restart the phone N times over USB, time the desktop, keep evidence of a start without desktop after 50 s
SP=/tmp/claude-1001/s/794689561103/scratchpad; N=$1; O=$2; mkdir -p $O; P="timeout 10 bash $SP/p.sh -n"
read -r -d '' Q <<'Q1'
hz=100; up=$(cut -d. -f1 /proc/uptime); p=$(pgrep -x lomiri | head -1); c=$(pgrep -f lomiri-system-compositor | head -1)
t() { [ -n "$1" ] && sed 's/.*) //' /proc/$1/stat 2>/dev/null | awk '{printf "%d", $20/100}'; }
echo "up=$up comp=$(t $c) lomiri=$(t $p) boot=$(cut -c1-8 /proc/sys/kernel/random/boot_id) faults=$(dmesg | grep -cE 'SError|Unhandled fault|Oops:|\] BUG: |rcu.*stall') unlocked=$([ -n "$p" ] && ls -l /proc/$p/fd 2>/dev/null | grep -c mali)"
Q1
read -r -d '' E1 <<'Q2'
for n in lomiri-system-compositor lightdm repowerd composer allocator surfaceflinger; do for p in $(pgrep -f $n); do echo "##### $n $p $(tr '\0' ' ' < /proc/$p/cmdline | cut -c1-90)"; for t in /proc/$p/task/*; do echo "- $(cat $t/comm) $(sed 's/.*) //' $t/stat | cut -c1) $(cat $t/wchan)"; head -6 $t/stack 2>/dev/null; done; done; done
echo "##### log"; tail -40 /var/log/lightdm/unity-system-compositor.log; tail -20 /var/log/lightdm/lightdm.log; echo "##### dmesg"; dmesg | tail -300
Q2
last=$($P 'cut -c1-8 /proc/sys/kernel/random/boot_id')
for i in $(seq $N); do
 $P 'sync; systemctl reboot' >/dev/null 2>&1; sleep 25; r=""; hung=0
 for k in $(seq 60); do r=$($P "$Q" 2>/dev/null); [[ "$r" == *boot=* && "$r" != *boot=$last* ]] && { [[ "$r" =~ lomiri=[0-9]+ ]] && break; u=${r#up=}; u=${u%% *}; [ "$u" -gt 50 ] && [ $hung = 0 ] && { hung=1; $P "$E1" > $O/hang-$i.txt 2>&1; echo "$i no desktop at $u s, evidence saved"; }; }; sleep 2; done
 [ -z "$r" ] && { echo "$i phone did not come back"; exit 1; }
 echo "$i $r hung=$hung"; last=$(grep -oE 'boot=[0-9a-f]+' <<<"$r" | cut -d= -f2); sleep 6
done; echo LOOPEND
