#!/bin/sh
# M17.2, on the phone as root: keep the kernel log and the camera lines of Android's log on disk while the owner uses the Camera app.
#   camera_watch.sh start | stop | report
# Written to disk every second, so a freeze keeps all but the last second. Pictures are not opened or copied.
D=/home/phablet/.a50cam; K=$D/kernel.log; A=$D/android.log
case "$1" in
start)
	mkdir -p $D; rm -f $K $A; echo "$(date +%T) start, uptime $(cut -d' ' -f1 /proc/uptime)" > $K
	setsid sh -c "dmesg -w >> $K" > /dev/null 2>&1 < /dev/null & echo $! > $D/pids
	setsid sh -c "lxc-attach -n android -- /system/bin/logcat -T 1 -v time >> $A" > /dev/null 2>&1 < /dev/null & echo $! >> $D/pids
	setsid sh -c "while [ -e $D/pids ]; do sync $K $A; sleep 1; done" > /dev/null 2>&1 < /dev/null &
	sleep 2; wc -l $K $A;;
stop)	for p in $(cat $D/pids); do kill -- -"$p"; done 2>/dev/null; rm -f $D/pids; sync; wc -l $K $A;;
report)
	echo "kernel faults: $(grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Oops|PAGE FAULT|blocked for more' $K)"
	grep -a -E 'running_start|running_stop|stream_on|stream_off|front_start|back_start|\[ERR\]|timeout|PAGE FAULT|overflow|HW_' $K | sed 's/^\[ *[0-9.]*\] //' | cut -c1-140 | sort | uniq -c | sort -rn | head -50
	echo "--- android"; grep -a -E ' [EF]/|[ /](E|F) ' $A | grep -a -iE 'camera|exynos|jpeg|gralloc|ion' | cut -c20-190 | sort | uniq -c | sort -rn | head -40;;
*) echo "usage: $0 start | stop | report"; exit 2;;
esac
