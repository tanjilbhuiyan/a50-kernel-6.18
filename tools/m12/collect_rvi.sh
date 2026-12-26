#!/bin/sh
# rvi (M16.3): GNSS driver on 6.18 - node, power-on, daemon handshake, message flow. No position data: the daemon log is
# filtered to driver/boot messages and NMEA is only counted. Read-only.
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
up() { cut -d. -f1 /proc/uptime; }
irqs() { awk '/gnss|11a00000/ {n = 0; for (i = 2; i <= 9; i++) n += $i; printf "%s=%d ", $NF, n}' /proc/interrupts; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|soft lockup|Oops|blocked for more'; }
echo "M16RVI_START uptime=$(up)"
ls -l /dev/gnss_ipc
for i in 1 2 3 4; do
    echo "SAMPLE uptime=$(up) $(irqs)udc=$(cat /sys/class/udc/*/state) faults=$(faults)"
    sleep 5
done
echo "KERNEL"; dmesg | grep -a -iE 'gnss|11a00000' | tail -40
echo "PROCESSES"; ps -eo pid,user,etimes,args | grep -E 'gpsd|gnss' | grep -v grep | cut -c1-110
echo "DAEMON"; timeout 10 /android/system/bin/logcat -d -s gpsd 2>/dev/null | grep -aiE 'kepler|bcmd|XPORT|codeload|firmware|ROM|errno|state_handle' | grep -aviE 'lat|lon|nmea' | cut -c1-170 | tail -30
echo "MODEM $(dbus-send --system --print-reply --dest=org.ofono /ril_1 org.ofono.NetworkRegistration.GetProperties 2>/dev/null | grep -A1 '"Status"' | tail -1 | grep -o '"[a-z]*"')"
echo "DEFERRED"; cat /sys/kernel/debug/devices_deferred
echo "M16RVI_DONE uptime=$(up)"
