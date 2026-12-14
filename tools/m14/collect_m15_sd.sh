#!/bin/sh
# Read-only identification, mount state and throughput on the same card as stock.
export LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
printf 'kernel=%s uptime=%s\n' "$(uname -r)" "$(cut -d. -f1 /proc/uptime)"
for card in /sys/class/mmc_host/mmc0/mmc0:*; do
    [ -r "$card/type" ] || continue
    printf 'card name=%s type=%s\n' "$(cat "$card/name")" "$(cat "$card/type")"
done
awk '$1 ~ /^\/dev\/mmcblk0/ { print $1, $3, $4 }' /proc/mounts
if [ -b /dev/mmcblk0 ]; then
    printf 'sectors=%s\n' "$(cat /sys/block/mmcblk0/size)"
    for sample in 1 2; do
        printf 'read sample %s\n' "$sample"
        timeout 95 dd if=/dev/mmcblk0 of=/dev/null bs=1M count=256 || exit 1
    done
else
    printf 'block=absent\n'
fi
for file in /sys/kernel/debug/mmc0/ios /sys/kernel/debug/clk/gout_fsys_mmc_card_sdclkin/clk_rate; do
    if [ -r "$file" ]; then
        printf '%s\n' "$file"
        cat "$file"
    fi
done
dmesg | grep -Ei '13550000.mmc|mmc0:|mmcblk0|microSD rail' | tail -50
printf 'M15_SD_DONE\n'
