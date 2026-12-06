#!/bin/sh
# Sample battery current/capacity/status and the panel brightness every 20 s for ~13 min, into /var/log/m13/<name>.txt.
# Runs on the phone (stock or 6.18) detached; used for the screen-off drain comparison (G3).
OUT=/var/log/m13/${1:-current}.txt
mkdir -p /var/log/m13 2>/dev/null
: > "$OUT" 2>/dev/null
i=0
while [ "$i" -lt 40 ]; do
    i=$((i + 1))
    printf 'T=%s i=%s cap=%s st=%s bl=%s\n' \
        "$(cut -d. -f1 /proc/uptime)" \
        "$(cat /sys/class/power_supply/battery/current_now 2>/dev/null)" \
        "$(cat /sys/class/power_supply/battery/capacity 2>/dev/null)" \
        "$(cat /sys/class/power_supply/battery/status 2>/dev/null)" \
        "$(cat /sys/class/backlight/*/brightness 2>/dev/null | head -1)" >> "$OUT"
    sleep 20
done
