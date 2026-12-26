#!/bin/sh
# Read-only microSD scan: $SZ (50) MB at each offset (MB), speed and card re-inits per piece. usage: sd_scan.sh OFFSET...
R() { dmesg | grep -a -c 'slot req [34]00000Hz'; }
for o in "$@"; do
	echo 1 > /proc/sys/vm/drop_caches; r=$(R); a=$(date +%s%N)
	n=$(timeout ${T:-12} busybox dd if=/dev/mmcblk0 bs=1M count=${SZ:-50} skip=$o 2>/dev/null | wc -c); b=$(date +%s%N)
	echo "offset $o MB: $((n / 1048576)) MB $((n / ((b - a) / 1000))) MB/s resets $(($(R) - r))"
done
