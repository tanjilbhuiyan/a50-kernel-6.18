#!/bin/bash
# ERASES the microSD card and makes one ext4 partition owned by phablet. Needs the owner's go for the card.
# usage: sd_format_ext4.sh EXPECTED_SIZE_MB   (refuses if the card in the slot has another size)
set -eu
D=$(basename /sys/devices/platform/soc@0/13550000.mmc/mmc_host/mmc*/mmc*:*/block/mmcblk*)
[[ $D =~ ^mmcblk[0-9]$ && $(cat /sys/block/$D/device/type) == SD ]] || { echo "no SD card"; exit 1; }
[[ $(( $(cat /sys/block/$D/size) / 2048 )) == "$1" ]] || { echo "unexpected size"; exit 1; }
for m in $(awk -v d="^/dev/${D}p" '$1 ~ d {print $2}' /proc/mounts); do umount "$m"; echo "unmounted $m"; done
! grep -q "^/dev/$D" /proc/mounts || { echo "still mounted"; exit 1; }
for p in /dev/${D}p*; do wipefs -aq "$p"; done
wipefs -aq /dev/$D
parted -s -a optimal /dev/$D mklabel gpt mkpart microsd ext4 4MiB 100%
udevadm settle; [ -b /dev/${D}p1 ]
# Without the two newest features, so that the stock 4.14 kernel can mount it as well.
mkfs.ext4 -q -F -L MICROSD -m 0 -O ^orphan_file,^metadata_csum_seed -E root_owner=32011:32011,nodiscard /dev/${D}p1
sync; e2fsck -fn /dev/${D}p1 | tail -1; udevadm trigger --action=change /dev/${D}p1; echo FORMAT_DONE
