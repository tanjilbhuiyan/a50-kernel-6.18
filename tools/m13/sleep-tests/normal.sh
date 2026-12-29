# everyday state again after quiet.sh; prints when Wi-Fi and modem are back
systemctl start sensorfwd; ip link set wlan0 up; for m in /ril_0 /ril_1; do dbus-send --system --print-reply --dest=org.ofono $m org.ofono.Modem.SetProperty string:Online variant:boolean:true >/dev/null 2>&1; done
for p in /sys/devices/system/cpu/cpufreq/policy*; do echo schedutil > $p/scaling_governor; done
for i in $(seq 1 18); do W=$(nmcli -t -f DEVICE,STATE dev | grep ^wlan0: | cut -d: -f2); R=$(dbus-send --system --print-reply --dest=org.ofono /ril_1 org.ofono.NetworkRegistration.GetProperties 2>/dev/null | grep -A1 '"Status"' | grep -oE '"(registered|roaming)"'); [ "$W" = connected ] && [ -n "$R" ] && break; sleep 2; done
echo "Wi-Fi $W, modem ${R:-not registered}, sensors $(systemctl is-active sensorfwd), $(cat /sys/devices/system/cpu/cpufreq/policy0/scaling_governor)"; ping -c 2 -W 2 -I wlan0 1.1.1.1 2>&1 | grep -oE "[0-9]+ received"
