#!/bin/sh
# M15.3 + M15.5 on one image: microSD host state and the SM5713 torch LED (on/off verified through the fuel-gauge draw).
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m15d.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops|SysMMU.*fault' || true; }
cur() { cat /sys/class/power_supply/battery/current_now 2>/dev/null; }
log "M15D_START uptime=$(up) kernel=$(uname -r)"
wait_up 110
log "M15D_MMC hosts=$(ls /sys/class/mmc_host 2>/dev/null | tr '\n' ' ') platform=$(ls -d /sys/bus/platform/devices/13550000.mmc 2>/dev/null) driver=$(readlink /sys/bus/platform/devices/13550000.mmc/driver 2>/dev/null | xargs -r basename)"
log "M15D_LEDS $(ls /sys/class/leds 2>/dev/null | tr '\n' ' ')"
log "M15D_TORCH_SYSFS $(for f in max_brightness brightness; do printf '%s=%s ' "$f" "$(cat /sys/class/leds/torch/$f 2>/dev/null)"; done)"
log "M15D_DMESG_TORCH"
dmesg | grep -a -iE "sm5713-torch|torch cell|leds? .*torch" | tail -6 | sed 's/^/    /' | tee -a "$OUT"
log "M15D_CURRENT_IDLE $(cur) uA"
log "M15D_TORCH_ON_NOW (torch on for 6 s)"
printf '1\n' > /sys/class/leds/torch/brightness
sleep 3
log "M15D_CURRENT_TORCH $(cur) uA"
sleep 3
printf '0\n' > /sys/class/leds/torch/brightness
sleep 2
log "M15D_TORCH_OFF brightness=$(cat /sys/class/leds/torch/brightness 2>/dev/null) current=$(cur) uA"
wait_up 190
log "M15D_MMC_190S hosts=$(ls /sys/class/mmc_host 2>/dev/null | tr '\n' ' ')"
log "faults=$(faults)"
log "M15D_DONE uptime=$(up)"
