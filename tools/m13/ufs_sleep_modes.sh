# storage sleep methods on one image: gate = link sleep between requests, rpm = device sleep after 2 s. $1 = data | power
B=/sys/class/power_supply/battery; O=/run/a50-cmp-$1.txt; U=/sys/bus/platform/devices/13520000.ufs; D=/home/phablet/.a50cam; echo "$(uname -r) up $(cut -d. -f1 /proc/uptime) $1" > $O
log() { echo "$*" >> $O; }
gate() { echo $1 > $U/clkgate_enable; }; rpm() { for d in $U/host0/target0:0:0/0:0:0:*; do echo $1 > $d/power/control; done; }
trap 'gate 1; rpm auto; [ -e /run/chg14 ] && python3 -I /run/chg.py on >> $O; rm -f $D/.a50w.*; log "faults $(dmesg | grep -cE "SError|Unhandled fault|Oops:|ufshcd.*(err|fail|timed|timeout)|AFC lock|I/O error")"; log END' EXIT
log "gate $(cat $U/clkgate_enable) delay $(cat $U/clkgate_delay_ms) ms, rpm $(cat $U/host0/target0:0:0/0:0:0:0/power/control)"
set_m() { case $1 in gate) gate 1; rpm on;; rpm) gate 0; rpm auto;; both) gate 1; rpm auto;; none) gate 0; rpm on;; esac; sleep 1; }
if [ $1 = data ]; then
 for M in none gate rpm; do set_m $M; bad=0; w=; for i in 1 2 3 4 5 6; do head -c 1048576 /dev/urandom > /run/w; h=$(md5sum < /run/w); cp /run/w $D/.a50w.$i; sync; echo 3 > /proc/sys/vm/drop_caches; sleep 2.6; t=$(date +%s%N); dd if=$D/.a50w.$i of=/dev/null bs=4k count=1 iflag=direct 2>/dev/null; w="$w $((($(date +%s%N)-t)/100000))"; [ "$(dd if=$D/.a50w.$i bs=1M iflag=direct 2>/dev/null | md5sum)" = "$h" ] || bad=$((bad+1)); done; log "$M: wrong data $bad, first 4 KB after a pause, in 0.1 ms:$w"; done
 for M in none gate both; do set_m $M; v=; for i in 1 2 3; do t=$(date +%s%N); r=$(timeout 25 python3 -I $D/gst_run.py "filesrc location=/home/phablet/Videos/a50-video-test.mp4 ! qtdemux ! h264parse ! v4l2h264dec ! fakesink sync=false" 20 2>&1 | tail -1 | cut -c1-24); v="$v [$r $((($(date +%s%N)-t)/1000000)) ms]"; done; log "video $M:$v"; done
else
 rm -f /run/chg14; python3 -I /run/chg.py off >> $O
 off() { n=0; for i in $(seq 40); do [ $((i%8)) = 3 ] && gdbus call --system --dest com.canonical.Unity.Screen --object-path /com/canonical/Unity/Screen --method com.canonical.Unity.Screen.setScreenPowerMode off 0 >/dev/null; if [ "$(cat /sys/class/graphics/fb0/blank)" = 4 ]; then n=$((n+1)); else n=0; fi; [ $n -ge 3 ] && break; sleep 1; done; }
 off; for M in $2; do set_m $M; sleep 4; s=; for i in 1 2 3 4 5; do sleep 3; s="$s $((-$(cat $B/current_now)/1000))"; done; log "$M blank=$(cat /sys/class/graphics/fb0/blank) mA:$s"; done
fi
