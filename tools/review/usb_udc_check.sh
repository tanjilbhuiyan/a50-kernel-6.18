#!/bin/bash
# A50 diagnostic (rve): runs once before usb-moded.service on 6.18.
# Healthy boot: one kernel log line. No USB device controller: save the kernel log on userdata, sync, then bind the
# dwc3 driver once more. The log is saved first because the retry may hang. Always exits 0: usb-moded must still start.
# bash, not sh: dash prints "I/O error" for every failed write and hides the errno.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
SYS=${A50_SYS:-/sys} STORE=${A50_STORE:-/userdata/a50-usb} KMSG=${A50_KMSG:-/dev/kmsg}
say() { echo "<4>A50USB: $*" >> "$KMSG"; }
udc() { ls "$SYS/class/udc" 2>/dev/null | head -n 1; }

for _ in 1 2 3 4 5 6; do
    name=$(udc)
    [ -n "$name" ] && { say "udc=$name present, nothing to do"; exit 0; }
    sleep 0.5
done
say "no UDC after 3 s"

dir=$STORE/$(cat "$SYS/../proc/sys/kernel/random/boot_id" 2>/dev/null || cat /proc/sys/kernel/random/boot_id)
saved=no
if [ "$(ls "$STORE" 2>/dev/null | wc -l)" -lt 10 ] && (umask 077; mkdir -p "$dir"); then
    dmesg > "$dir/dmesg-before.txt" 2>&1
    {
        uname -a
        cat /proc/uptime
        echo "== deferred"; cat "$SYS/kernel/debug/devices_deferred"
        for d in dwc3 exynos-dwc3 phy_exynos_usbdrd; do echo "== $d"; ls -l "$SYS/bus/platform/drivers/$d"; done
        echo "== usb devices"; ls "$SYS/bus/platform/devices" | grep -E '13200000|131d0000'
    } > "$dir/state-before.txt" 2>&1
    sync "$dir"/* "$dir" && saved=yes
fi
say "log saved=$saved, retrying the dwc3 bind"

result=$( (echo 13200000.usb > "$SYS/bus/platform/drivers/dwc3/bind") 2>&1 ) && result=ok
sleep 1
name=$(udc)
say "retry result: ${result##*: }; udc=${name:-none}"
if [ "$saved" = yes ]; then
    dmesg > "$dir/dmesg-after.txt" 2>&1
    echo "retry: $result; udc=${name:-none}" > "$dir/result.txt"
    sync "$dir"/* "$dir"
fi
exit 0
