# Wi-Fi channel rules and hotspot; run as root on the phone, ends on the network it started with
m() { echo "$1: marks=$(iw phy | grep -cE 'no IR|radar')"; }
prev=$(nmcli -t -f UUID,DEVICE con show --active | grep ':wlan0$' | cut -d: -f1)
trap 'nmcli con delete a50-ap >/dev/null 2>&1; [ -n "$prev" ] && timeout 25 nmcli con up "$prev" >/dev/null 2>&1; nmcli -t -f DEVICE,STATE dev | grep "^wlan0"; ping -c5 -i0.3 -W2 -I wlan0 1.1.1.1 | tail -2 | head -1; dmesg | grep -cE "SError|Unhandled fault|Oops:|regulatory domain detected|failed to set the regulatory"' EXIT
echo "up $(cut -d. -f1 /proc/uptime) s"; iw dev | grep Interface; m "after start"; iw reg get | sed -n '/^phy/,$p'
iw phy | grep -E "\* (2462|2467|2472|2484|5180|5260|5500|5720|5745)\."
iw reg set US; sleep 4; m "4 s after a country request"
psk=$(head -c 12 /dev/urandom | md5sum | cut -c1-16)
ap() { nmcli con add type wifi con-name a50-ap autoconnect no ssid a50-hotspot-test ifname wlan0 mode ap $2 ipv4.method shared ipv6.method disabled wifi-sec.key-mgmt wpa-psk wifi-sec.psk "$psk" >/dev/null; timeout 14 nmcli con up a50-ap >/dev/null 2>&1 && echo "hotspot $1: UP $(iw dev wlan0 info | grep -oE 'channel.*')$(iw dev wlan0 link | grep -o 'freq.*')" || echo "hotspot $1: FAILED"; nmcli con delete a50-ap >/dev/null 2>&1; sleep 1; }
ap "no channel given" ""; ap "2.4 GHz" "802-11-wireless.band bg"; ap "5 GHz" "802-11-wireless.band a"
dmesg | grep -E "mlme_start_cfm|slsi_start_ap" | tail -3 | cut -c1-140
