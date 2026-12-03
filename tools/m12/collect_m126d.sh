#!/bin/sh
# M12.6 D: panel backlight. /sys/class/backlight/panel must exist (max 255, default 128); a scripted brightness sweep
# (32 -> 96 -> 160 -> 224 -> 128) must produce DCS 0x51 writes with no timeouts, and the owner sees the panel dim and
# brighten. Also records whether repowerd initialises a real BrightnessControl (not the Null fallback).
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
BL=/sys/class/backlight/panel
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP' || true; }
printf 'M126D_START uptime=%s\n' "$(up)"
wait_up 100
printf '\nM126D_BACKLIGHT\n'
printf 'exists=%s\n' "$([ -d $BL ] && echo yes || echo no)"
[ -d "$BL" ] && { printf 'max_brightness=%s brightness=%s type=%s\n' "$(cat $BL/max_brightness)" "$(cat $BL/brightness)" "$(cat $BL/type 2>/dev/null)"; }
ls /sys/class/backlight/ 2>&1
printf '\nM126D_DRIVER\n'
dmesg | grep -a -E 'backlight|DCS 0x51' | tail -n 8
printf '\nM126D_REPOWERD\n'
journalctl -b -u repowerd --no-pager -o cat 2>/dev/null | grep -i -E "brightness|backlight" | tail -n 6
printf '\nM126D_SWEEP (owner: watch the screen)\n'
if [ -d "$BL" ]; then
    for v in 32 96 160 224 128; do
        printf '%s > brightness rc=' "$v"
        echo "$v" > "$BL/brightness"; echo "$?"
        printf 'T=%s read=%s dcs_warn=%s\n' "$(up)" "$(cat $BL/brightness)" "$(dmesg | grep -a -c 'DCS 0x51')"
        sleep 3
    done
else
    echo "M126D_NO_BACKLIGHT"
fi
printf '\nM126D_END\n'
[ -d "$BL" ] && { printf 'max=%s final=%s\n' "$(cat $BL/max_brightness)" "$(cat $BL/brightness)"; }
dmesg | grep -a -E 'backlight|DCS 0x51.*FIFO' | tail -n 6
printf 'faults=%s\n' "$(faults)"
printf '\nM126D_DONE uptime=%s\n' "$(up)"
