#!/bin/sh
# rvj (M16.2): do sensor events reach user space? Buffers, HAL enable errors, hub interrupts. Read-only.
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
hub() { awk '/contexthub/ {n = 0; for (i = 2; i <= 9; i++) n += $i; s += n} END {print s}' /proc/interrupts; }
echo "M16RVJ_START uptime=$(cut -d. -f1 /proc/uptime)"
for d in /sys/bus/iio/devices/iio:device*; do
    echo "BUF $(cat $d/name) en=$(cat $d/buffer/enable) len=$(cat $d/buffer/length) avail=$(cat $d/buffer/data_available)"
done
a=$(hub); sleep 5; echo "HUB irqs in 5 s: $(($(hub) - a))"
echo "FAULTS $(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Oops|blocked for more|stack-protector|overflow')"
echo "MODEM $(dbus-send --system --print-reply --dest=org.ofono /ril_1 org.ofono.NetworkRegistration.GetProperties 2>/dev/null | grep -A1 '"Status"' | tail -1 | grep -o '"[a-z]*"')"
echo "UDC $(cat /sys/class/udc/*/state) WIFI $(nmcli -t -f DEVICE,STATE dev | grep ^wlan0) SOUND $(grep -c '^ *[0-9]' /proc/asound/cards) GNSS $(ls /dev/gnss_ipc)"
echo "M16RVJ_DONE uptime=$(cut -d. -f1 /proc/uptime)"
