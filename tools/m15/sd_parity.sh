#!/bin/bash
# M15.3 microSD parity: card identity, negotiated mode and read throughput. Read-only on the card (no mount, no writes),
# so the owner's data cannot be touched. Run the same script on stock and on 6.18.
# Usage: sd_parity.sh PHONE_IP OUT_FILE
set -euo pipefail
ip=${1:?usage: sd_parity.sh PHONE_IP OUT_FILE}
out=${2:?usage: sd_parity.sh PHONE_IP OUT_FILE}
remote=$(cat <<'REMOTE'
dev=$(ls /dev/mmcblk0 2>/dev/null || true)
echo "kernel=$(uname -r)"
echo "hosts=$(ls /sys/class/mmc_host 2>/dev/null | tr '\n' ' ')"
for d in /sys/class/mmc_host/mmc0/mmc0:*; do
    [ -e "$d" ] || continue
    echo "card name=$(cat "$d/name" 2>/dev/null) type=$(cat "$d/type" 2>/dev/null) manfid=$(cat "$d/manfid" 2>/dev/null)"
done
for s in /sys/class/mmc_host/mmc0/mmc0:*/speed; do
    [ -e "$s" ] && echo "  speed=$(cat "$s")"
done
if [ -b "$dev" ]; then
    sectors=$(cat /sys/block/mmcblk0/size)
    echo "block=$(basename "$dev") size_mb=$((sectors / 2048)) partitions=$(ls /dev/mmcblk0p* 2>/dev/null | wc -l)"
    echo "read_test:"
    # no O_DIRECT: Android toybox dd has no iflag=; read 256 MiB raw so cache effects wash out
    dd if="$dev" of=/dev/null bs=1M count=256 2>&1 | tail -1 | sed 's/^/  /'
    dd if="$dev" of=/dev/null bs=1M count=256 2>&1 | tail -1 | sed 's/^/  /'
else
    echo "block=absent"
fi
echo "dmesg:"
dmesg | grep -a -iE 'mmc0|mmcblk|dw_mmc|dwmmc' | tail -8 | sed 's/^/  /'
REMOTE
)
printf '%s\n' "$remote" | timeout -k 3 150 ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=yes \
    -o HostKeyAlias=192.168.0.171 "root@$ip" sh -s > "$out" 2>&1 || true
sed -E 's/[0-9]{10,}/<digits>/g' "$out" > "$out.m" && mv "$out.m" "$out"
cat "$out"
