# only.sh modem|wifi|sensors|none: exactly this one stays on, the others off; governor performance as in quiet.sh
K=$1; [ "$K" = sensors ] || systemctl stop sensorfwd
[ "$K" = wifi ] || ip link set wlan0 down
[ "$K" = modem ] || for m in /ril_0 /ril_1; do dbus-send --system --print-reply --dest=org.ofono $m org.ofono.Modem.SetProperty string:Online variant:boolean:false >/dev/null 2>&1; done
for p in /sys/devices/system/cpu/cpufreq/policy*; do echo performance > $p/scaling_governor; done; sleep 2
echo "only $K: sensors $(systemctl is-active sensorfwd), wlan0 $(cat /sys/class/net/wlan0/operstate), modem $(dbus-send --system --print-reply --dest=org.ofono /ril_1 org.ofono.NetworkRegistration.GetProperties 2>/dev/null | grep -A1 '"Status"' | grep -oE '"(registered|roaming)"' || echo off)"
