# internal bus levels, from the battery with the cable in; every step is written to the disk first, in case one hangs
I=/sys/class/devfreq/bus-int; B=/sys/class/power_supply/battery; O=/userdata/a50-int.txt; echo "$(uname -r)" > $O
trap 'echo 667000000 > $I/max_freq; python3 -I /run/chg.py on >> $O; echo END >> $O; cat $O' EXIT
log() { echo "$*" >> $O; sync $O; }
m() { s=; for i in $(seq $2); do sleep 3; s="$s $((-$(cat $B/current_now)/1000))"; done; log "$1 int=$(($(cat $I/cur_freq)/1000000)) vdd_int=$(cat /sys/class/regulator/*/name | grep -n '^vdd_int$' >/dev/null && for r in /sys/class/regulator/*; do [ "$(cat $r/name)" = vdd_int ] && cat $r/microvolts; done) lowest/median: $(echo $s | tr ' ' '\n' | sort -n | awk '{a[NR]=$1} END {print a[1], a[int((NR+1)/2)]}') :$s"; }
python3 -I /run/chg.py off >> $O; sleep 5
for f in $1; do log "to $f"; echo ${f}000000 > $I/max_freq; sleep 4; m "$f" 6; done
log "faults $(dmesg | grep -cE 'SError|Unhandled fault|Oops:|ufs.*error')"
