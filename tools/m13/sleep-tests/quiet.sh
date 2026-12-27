#!/bin/sh
# quiet.sh: until the next restart: sensor service stopped, Wi-Fi link down, modem radio off, CPU speed fixed
systemctl stop sensorfwd; ip link set wlan0 down 2>&1 | head -1
for m in $(dbus-send --system --print-reply --dest=org.ofono / org.ofono.Manager.GetModems 2>/dev/null | grep -oE '"/ril_[0-9]"' | tr -d '"' | sort -u); do dbus-send --system --print-reply --dest=org.ofono $m org.ofono.Modem.SetProperty string:Online variant:boolean:false >/dev/null 2>&1; echo "$m radio off: $?"; done
for p in /sys/devices/system/cpu/cpufreq/policy*; do echo performance > $p/scaling_governor; done
echo "sensors $(systemctl is-active sensorfwd), wlan0 $(cat /sys/class/net/wlan0/operstate 2>/dev/null)"
