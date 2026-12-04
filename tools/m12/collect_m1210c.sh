#!/bin/sh
# M12.10 C: WPA3/SAE enabled in the SCSC port. Join with the *existing* SAE profile that is active on stock
# (key-mgmt=sae, interface-name=wlan0) - no profile changes, no unbinding. Verifies the phy feature list and the
# association/DHCP/gateway. Privacy: state words only; no IP, SSID, MAC or BSSID is printed.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m12; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m1210c.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
log "M1210C_START uptime=$(up) kernel=$(uname -r)"
wait_up 100
log "M1210C_IFACES $(nmcli -t -f DEVICE,TYPE,STATE dev 2>/dev/null | grep -E ':wifi' | paste -sd' ')"
log "M1210C_PHY_FEATURES"
iw phy phy0 2>/dev/null | sed -n '/Supported interface modes/,/software interface modes/p' | head -12 | sed 's/^/    /' | tee -a "$OUT"
iw phy phy0 2>/dev/null | grep -i -E "sae|feature|auth" | head -6 | sed 's/^/    /' | tee -a "$OUT"
u=$(nmcli -t -f UUID,TYPE,NAME con show 2>/dev/null | awk -F: '$2=="802-11-wireless"' | while IFS=: read -r uuid type name; do
        km=$(nmcli -g 802-11-wireless-security.key-mgmt con show "$uuid" 2>/dev/null)
        ifn=$(nmcli -g connection.interface-name con show "$uuid" 2>/dev/null)
        [ "$km" = sae ] && [ "$ifn" = wlan0 ] && echo "$uuid"
    done | head -n 1)
log "M1210C_PROFILE sae_wlan0=${u:+found}"
[ -n "$u" ] || { log "M1210C_NO_PROFILE"; }
[ -n "$u" ] && log "M1210C_UP $(nmcli con up "$u" 2>&1 | tail -2 | sed 's/[0-9]\{10,\}/<digits>/g')"
i=0; ip4=; st=
while [ $i -lt 80 ]; do
    st=$(nmcli -t -f DEVICE,STATE dev 2>/dev/null | awk -F: '$1=="wlan0"{print $2}')
    ip4=$(ip -4 -o addr show dev wlan0 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -n 1)
    [ "$st" = connected ] && [ -n "$ip4" ] && break
    sleep 2; i=$((i + 1))
done
log "M1210C_JOIN state=${st:-none} ip_present=$([ -n "$ip4" ] && echo yes || echo no) waited=$((i * 2))s"
if [ -n "$ip4" ]; then
    gw=$(ip route show default dev wlan0 2>/dev/null | awk '{print $3; exit}')
    if [ -n "$gw" ] && ping -c 3 -W 2 "$gw" >/dev/null 2>&1; then log "M1210C_PING gateway ok (address not printed)"; else log "M1210C_PING gateway failed"; fi
    iw dev wlan0 link 2>/dev/null | grep -E 'freq|signal|authorized' | sed 's/^/    /' | tee -a "$OUT"
fi
log "M1210C_WPA $(journalctl -b -u wpa_supplicant --no-pager -o cat 2>/dev/null | grep -E "Trying to associate|CTRL-EVENT-CONNECTED|4-Way|Failed" | tail -5 | sed -E 's/([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}/<mac>/g' | cut -c1-110 | tr '\n' '|')"
log "M1210C_END faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops')"
log "M1210C_DONE uptime=$(up)"
