#!/bin/sh
# stor.sh: internal storage and card: 200 MB written, read back from the medium and compared; errors of both hosts
for d in /home/phablet/.a50cam $(mount | awk '/mmcblk/{print $3; exit}'); do f=$d/.a50t; dd if=/dev/urandom of=/run/a50t bs=1M count=50 2>/dev/null; h=$(sha256sum < /run/a50t); ok=1; for i in 1 2 3 4; do cat /run/a50t > $f.$i || ok=0; done; sync; echo 3 > /proc/sys/vm/drop_caches
for i in 1 2 3 4; do [ "$(sha256sum < $f.$i)" = "$h" ] || ok=0; rm -f $f.$i; done; echo "STORAGE $(df $d | awk 'END{print $1}') ok=$ok"; done; rm -f /run/a50t
echo "storage errors $(dmesg | grep -iE "ufs|mmc|blk_update|I/O error|EXT4-fs" | grep -iE "error|fail|timeout|abort|reset" | grep -viE "errors=remount|failed to init|pm_op" | wc -l)"; dmesg | grep -iE "ufshcd|mmc_host|I/O error|EXT4-fs error" | grep -iE "error|fail|timeout|abort" | cut -c1-120 | tail -4
