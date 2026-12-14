#!/bin/sh
# M15.3 microSD bring-up check: is the dwmmc2 host bound, does the CD GPIO read, and does it stay sane without a card.
# A card is only needed for the mount/throughput half; the host and detect path are verifiable now.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m15c.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops|SysMMU.*fault' || true; }
mmc_state() {
    printf 'hosts=%s\n' "$(ls /sys/class/mmc_host 2>/dev/null | tr '\n' ' ')"
    for h in /sys/class/mmc_host/*; do
        [ -e "$h" ] || continue
        printf '  %s devices=%s\n' "$(basename $h)" "$(ls $h/$(basename $h):* 2>/dev/null | tr '\n' ' ')"
    done
    printf '  block=%s\n' "$(ls /sys/block/mmcblk* 2>/dev/null | tr '\n' ' ')"
    printf '  platform=%s driver=%s\n' "$(ls -d /sys/bus/platform/devices/13550000.mmc 2>/dev/null)" \
        "$(readlink /sys/bus/platform/devices/13550000.mmc/driver 2>/dev/null | xargs -r basename)"
    printf '  cd_gpio=%s\n' "$(cat /sys/bus/platform/devices/13550000.mmc/../13550000.mmc/cd_gpio 2>/dev/null)"
}
log "M15C_START uptime=$(up) kernel=$(uname -r)"
wait_up 120
log "M15C_HOST $(mmc_state)"
log "M15C_DMESG_MMC"
dmesg | grep -a -iE "dw_mmc|mmc0|mmc1|mmc2|gpf2|cd-gpio" | tail -20 | sed 's/^/    /' | tee -a "$OUT"
log "M15C_PINCTRL $(grep -a -c 'dwmmc' /sys/kernel/debug/pinctrl/*/pinmux-pins 2>/dev/null | tail -1)"
log "M15C_DEVFREQ $(for d in 11500000.mali bus-mif; do printf '%s=%s ' "$d" "$(cat /sys/class/devfreq/$d/cur_freq 2>/dev/null)"; done)"
wait_up 200
log "M15C_HOST_200S $(mmc_state)"
log "faults=$(faults)"
log "M15C_DONE uptime=$(up)"
