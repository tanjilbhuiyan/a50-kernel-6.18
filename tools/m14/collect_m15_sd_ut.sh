#!/bin/sh
# M15.3 UT-layer card test (same kernel as m15v): the Ubuntu Touch stack mounting the card and a write test.
# Writes one temporary 64 MiB file on the first ext4 partition, then deletes it and unmounts.
export LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
printf 'kernel=%s uptime=%s\n' "$(uname -r)" "$(cut -d. -f1 /proc/uptime)"
# let the card enumerate (m15v: ~10 s, one 400 kHz retry)
i=0
while [ ! -b /dev/mmcblk0 ] && [ $i -lt 60 ]; do sleep 2; i=$((i + 1)); done
[ -b /dev/mmcblk0 ] || { printf 'card=absent\n'; exit 1; }
printf 'block=present parts=%s\n' "$(ls /dev/mmcblk0p* 2>/dev/null | wc -l)"
cat /sys/kernel/debug/mmc0/ios 2>/dev/null | head -12
echo "--- lsblk ---"
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT /dev/mmcblk0 2>/dev/null | head -10
echo "--- udisks (UT stack) ---"
if command -v udisksctl >/dev/null 2>&1; then
    timeout 20 udisksctl mount -b /dev/mmcblk0p1 2>&1 | head -3
    echo "udisks_state=$(timeout 10 udisksctl info -b /dev/mmcblk0p1 2>/dev/null | grep -i 'MountPoints\|MountPoint' | head -2 | tr '\n' ' ')"
else
    echo "udisksctl=absent"
fi
mount | grep -E "mmcblk0" | head -3
mnt=$(awk '$1 ~ /^\/dev\/mmcblk0p1/ {print $3; exit}' /proc/mounts)
if [ -z "$mnt" ]; then
    echo "--- manual rw mount ---"
    mnt=/run/mnt-sd
    mkdir -p "$mnt"
    if mount -t ext4 -o rw,noatime /dev/mmcblk0p1 "$mnt" 2>&1; then
        echo "mount=manual-ok $mnt"
    else
        echo "mount=failed"; mnt=
    fi
else
    echo "mount=already $mnt"
    mount -o remount,rw "$mnt" 2>/dev/null || true
fi
if [ -n "$mnt" ]; then
    f=$mnt/m15w-test.bin
    echo "--- write test 64 MiB ---"
    timeout 120 dd if=/dev/zero of="$f" bs=1M count=64 conv=fsync 2>&1 | tail -1
    sync
    echo "--- read back 64 MiB ---"
    timeout 120 dd if="$f" of=/dev/null bs=1M 2>&1 | tail -1
    rm -f "$f"; sync
    echo "write_test=cleaned"
    umount "$mnt" 2>&1 && echo "unmount=ok" || echo "unmount=failed"
fi
echo "--- raw read (256 MiB) ---"
timeout 95 dd if=/dev/mmcblk0 of=/dev/null bs=1M count=256 2>&1 | tail -1 || true
dmesg | grep -a -iE "mmc0|mmcblk0|microSD" | tail -6
echo "faults=$(dmesg | grep -a -c -E 'Unable to handle|Kernel panic|LOCKUP|Oops|SysMMU.*fault' || true)"
echo "M15W_UT_DONE"
