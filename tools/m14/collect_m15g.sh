#!/bin/sh
# M15.3 with the owner's card inserted: card identity, negotiated bus mode and raw read throughput, plus a torch smoke test.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m15g.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops|SysMMU.*fault' || true; }
log "M15G_START uptime=$(up) kernel=$(uname -r)"
wait_up 110
for d in /sys/class/mmc_host/mmc0/mmc0:*; do
    [ -e "$d" ] || continue
    log "M15G_CARD name=$(cat $d/name 2>/dev/null) type=$(cat $d/type 2>/dev/null) manfid=$(cat $d/manfid 2>/dev/null)"
done
dev=/dev/mmcblk0
if [ -b "$dev" ]; then
    sectors=$(cat /sys/block/mmcblk0/size 2>/dev/null)
    log "M15G_BLOCK size_mb=$((sectors / 2048)) partitions=$(ls /dev/mmcblk0p* 2>/dev/null | wc -l)"
    log "M15G_READ1 $(dd if=$dev of=/dev/null bs=1M count=256 2>&1 | tail -1)"
    log "M15G_READ2 $(dd if=$dev of=/dev/null bs=1M count=256 2>&1 | tail -1)"
else
    log "M15G_BLOCK absent"
fi
log "M15G_DMESG_SD"
dmesg | grep -a -iE "mmc0|mmcblk|dw_mmc|dwmmc" | tail -10 | sed 's/^/    /' | tee -a "$OUT"
log "M15G_HOST=$(ls /sys/class/mmc_host | tr '\n' ' ')"
log "M15G_TORCH=$(ls /sys/class/leds | tr '\n' ' ')"
c() { cat /sys/class/power_supply/battery/current_now 2>/dev/null; }
log "M15G_TORCH_IDLE $(c) uA"
printf '1\n' > /sys/class/leds/torch/brightness 2>/dev/null && sleep 5
log "M15G_TORCH_ON brightness=$(cat /sys/class/leds/torch/brightness 2>/dev/null) $(c) uA"
printf '0\n' > /sys/class/leds/torch/brightness 2>/dev/null && sleep 5
log "M15G_TORCH_OFF brightness=$(cat /sys/class/leds/torch/brightness 2>/dev/null) $(c) uA"
log "faults=$(faults)"
log "M15G_DONE uptime=$(up)"
