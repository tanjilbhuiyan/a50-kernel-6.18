#!/bin/bash
# M15.3 acceptance: the same 1000 MB three times, whole and with checksum (root, read-only on the card).
# usage: sd_accept.sh [OFFSET_MB]; needs a longer run: a throttled card reads about 11 MB/s.
D=$(basename /sys/devices/platform/soc@0/13550000.mmc/mmc_host/mmc*/mmc*:*/block/mmcblk*)	# mmcblk0, from rvv on mmcblk2
T=/sys/kernel/tracing; E=$T/events/mmc/mmc_request_done; O=${1:-5000}
up() { awk '{printf "%d", $1 * 1000}' /proc/uptime; }	# not date: without an RTC the clock steps when NTP answers
setups() { dmesg | grep -a -c "slot req [34]00000Hz"; }
echo > $T/trace; echo 'data_err != 0 || cmd_err != 0' > $E/filter; echo 1 > $E/enable; echo 1 > $T/tracing_on
echo "boot $(cut -c1-8 /proc/sys/kernel/random/boot_id), card set-ups before: $(setups)"
for i in 1 2 3; do
	echo 1 > /proc/sys/vm/drop_caches; a=$(up)
	h=$(busybox dd if=/dev/$D bs=1M count=1000 skip=$O 2>/dev/null | tee >(wc -c > /run/sd_n) | sha256sum | cut -c1-16)
	ms=$(( $(up) - a )); sleep 0.2; n=$(cat /run/sd_n)
	echo "run $i: $((n / 1048576)) MB in $((ms / 1000)) s = $((n / 1048576 * 1000 / ms)) MB/s, sha256 $h"
done
echo "failed requests: $(grep -c mmc_request_done: $T/trace), card set-ups after: $(setups)"
grep mmc_request_done: $T/trace | head -5 | cut -c1-200
echo 0 > $E/enable; echo 0 > $E/filter; echo > $T/trace; rm -f /run/sd_n; echo SD_ACCEPT_DONE
