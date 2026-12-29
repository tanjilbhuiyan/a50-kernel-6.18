# state of the phone after a sleep: what happened, and is the storage whole (runs on the phone, ~5 s)
D=$(mktemp); dmesg > $D
grep -E "PSCI SYS_SLEEP returned|woke cycle|wakeup source|DTZPC .* restore|is off after|Resume caused|PM: suspend exit|PM: .*fail|SError" $D | tail -14 | cut -c1-140
grep -E "Setting suspend-freq|Suspending Governors" $D | tail -3 | cut -c1-120
sed '1,/entering SYS_SLEEP/d' $D | grep -iE "I/O error|hibern8 exit failed|init failed|recovery failed|error -?[0-9]+$" | head -8 | cut -c1-140
echo "storage errors after the sleep: $(sed '1,/entering SYS_SLEEP/d' $D | grep -ciE 'I/O error|hibern8 exit failed|init failed|recovery failed')"
echo 3 > /proc/sys/vm/drop_caches; f=/userdata/a50-sleep-write.tmp
dd if=/dev/urandom of=$f bs=1M count=8 2>/dev/null; sync; a=$(md5sum < $f); echo 3 > /proc/sys/vm/drop_caches
[ -n "$a" ] && [ "$a" = "$(md5sum < $f)" ] && echo "write and read back OK" || echo "WRITE/READ FAILED"; rm -f $f
echo "$(uname -r) up $(cut -d. -f1 /proc/uptime) s, sleeps ok $(cat /sys/power/suspend_stats/success) failed $(cat /sys/power/suspend_stats/fail) resume errors $(cat /sys/power/suspend_stats/failed_resume)"
echo "faults $(grep -cE 'SError|Unable to handle|Internal error|Oops|I/O error' $D)"; rm -f $D
