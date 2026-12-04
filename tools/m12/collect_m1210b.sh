#!/bin/sh
# M12.10 B: Wi-Fi regression, corrected harness. The first attempt temporarily unbound every profile's
# interface-name, so NetworkManager picked a stale WPA-PSK profile for an SSID that the home router serves as WPA3
# (SAE) - the result was WRONG_KEY/"Failed to select authenticated key management type", not a kernel fault.
# Here the *active* stock profile shape is used directly: the SAE profile bound to wlan0, no unbinding.
# Privacy: state words only; no IP, SSID or MAC.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m12; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m1210b.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
log "M1210B_START uptime=$(up) kernel=$(uname -r)"
wait_up 100
log "M1210B_IFACES $(nmcli -t -f DEVICE,TYPE,STATE dev 2>/dev/null | grep -E ':wifi' | paste -sd' ')"
u=$(nmcli -t -f UUID,TYPE,NAME con show 2>/dev/null | awk -F: '$2=="802-11-wireless"' | while IFS=: read -r uuid type name; do
        km=$(nmcli -g 802-11-wireless-security.key-mgmt con show "$uuid" 2>/dev/null)
        ifn=$(nmcli -g connection.interface-name con show "$uuid" 2>/dev/null)
        [ "$km" = sae ] && [ "$ifn" = wlan0 ] && echo "$uuid"
    done | head -n 1)
log "M1210B_PROFILE sae_wlan0=${u:+found} (${#u} chars)"
[ -n "$u" ] && { log "M1210B_UP $(nmcli con up "$u" 2>&1 | tail -2 | sed 's/[0-9]\{10,\}/<digits>/g')"; }
i=0; ip4=; dev=wlan0; st=
while [ $i -lt 90 ]; do
    st=$(nmcli -t -f DEVICE,STATE dev 2>/dev/null | awk -F: -v d="$dev" '$1==d{print $2}')
    ip4=$(ip -4 -o addr show dev "$dev" 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -n 1)
    [ "$st" = connected ] && [ -n "$ip4" ] && break
    sleep 2; i=$((i + 1))
done
log "M1210B_JOIN dev=$dev state=${st:-none} ip_present=$([ -n "$ip4" ] && echo yes || echo no) waited=$((i * 2))s"
if [ -n "$ip4" ]; then
    gw=$(ip route show default dev "$dev" 2>/dev/null | awk '{print $3; exit}')
    if [ -n "$gw" ] && ping -c 3 -W 2 "$gw" >/dev/null 2>&1; then log "M1210B_PING gateway ok (address not printed)"; else log "M1210B_PING gateway failed"; fi
    iw dev "$dev" link 2>/dev/null | grep -E 'freq|signal' | sed 's/^[[:space:]]*/    /' | tee -a "$OUT"
fi
log "M1210B_END faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops')"
log "M1210B_DONE uptime=$(up)"
