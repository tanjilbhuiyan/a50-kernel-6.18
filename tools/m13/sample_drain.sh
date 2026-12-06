#!/bin/sh
# Screen-off idle drain sampler for the M13.5/G3 comparison. Holds a wakelock so the phone stays awake (6.18 has no
# autosuspend; comparing awake idle against awake idle), samples the battery charge counter every 30 s for ~10 min and
# releases the lock at the end. Output /var/log/m13/<name>.txt. Works on stock 4.14 and 6.18 (same sysfs names).
NAME=${1:-drain}
OUT=/var/log/m13/$NAME.txt
mkdir -p /var/log/m13 2>/dev/null
: > "$OUT" 2>/dev/null
LOCK=m13drain
echo "$LOCK" > /sys/power/wake_lock 2>/dev/null
i=0
while [ "$i" -lt 20 ]; do
    i=$((i + 1))
    printf 'T=%s cc=%s cap=%s i=%s st=%s bl=%s\n' \
        "$(cut -d. -f1 /proc/uptime)" \
        "$(cat /sys/class/power_supply/battery/charge_counter 2>/dev/null)" \
        "$(cat /sys/class/power_supply/battery/capacity 2>/dev/null)" \
        "$(cat /sys/class/power_supply/battery/current_now 2>/dev/null)" \
        "$(cat /sys/class/power_supply/battery/status 2>/dev/null)" \
        "$(cat /sys/class/backlight/*/brightness 2>/dev/null | head -1)" >> "$OUT"
    sleep 30
done
echo "" > /sys/power/wake_lock 2>/dev/null
printf 'END T=%s cc=%s\n' "$(cut -d. -f1 /proc/uptime)" "$(cat /sys/class/power_supply/battery/charge_counter 2>/dev/null)" >> "$OUT"
