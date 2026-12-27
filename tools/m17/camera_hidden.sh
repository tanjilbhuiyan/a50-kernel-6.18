#!/bin/sh
# M17.3, on the phone as root: preview and photo with a camera that Halium does not list. Usage: camera_hidden.sh 50|52
# 50 = wide (4HA), 52 = depth (GC5035). Needs camshot and camswap.so in Android's /data/local/tmp.
# Samsung's camera provider runs by hand for the test and is started normally again at the end.
A="lxc-attach -n android --clear-env"; T=/data/local/tmp; S=sec-camera-provider-4-0; id=${1:?camera number}
P=/vendor/bin/hw/vendor.samsung.hardware.camera.provider@4.0-service
n=$(dmesg | wc -l); L=/home/phablet/.a50cam
# The linker accepts vendor libraries only: the helper covers an unused one, in the private mount view of this process.
V=$(for l in /vendor/lib/libnfc*.so /vendor/lib/libril*.so /vendor/lib/libsec-ril*.so /vendor/lib/libgps*.so /vendor/lib/vendor.samsung.hardware.nfc*.so; do [ -f "$l" ] && echo "$l" && break; done)
[ -n "$V" ] || { echo "no library to cover"; exit 1; }
# "stop" alone does not end the service here (no process groups for init), so end the process, too.
$A -- /system/bin/setprop ctl.stop $S < /dev/null; pkill -9 -f "^$P"; sleep 1
$A -- /system/bin/unshare -m /system/bin/sh -c "mount -o rprivate none / 2>/dev/null || mount --make-rprivate /; mount -o bind $T/camswap.so $V && CAMSWAP=$id LD_PRELOAD=$V exec $P" < /dev/null > $L/provider.txt 2>&1 &
sleep 4
timeout 20 $A -- $T/camshot 2 $T/shot"$id".jpg < /dev/null
pkill -f "^$P"; sleep 1
$A -- /system/bin/setprop ctl.start $S < /dev/null
cat $L/provider.txt | head -5
dmesg | tail -n +$((n + 1)) > $L/shot"$id".dmesg
echo "kernel faults: $(grep -acE 'PAGE FAULT|WARNING:|Oops|SError|BUG' $L/shot"$id".dmesg)"
grep -aoE 'nm\([A-Z0-9_]*DVDD[A-Z0-9_]*\)|SEN:D:[0-9]' $L/shot"$id".dmesg | sort | uniq -c
sleep 1; $A -- /system/bin/getprop init.svc.$S < /dev/null
