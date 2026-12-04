#!/bin/sh
# M12.10: Wi-Fi regression test on the current 6.18 build. Boot-time state, then the proven M9.4/S7w join procedure
# (temporary, in-memory profile unbind), association + DHCP + gateway reachability, and the final dmesg lines.
# Privacy: no IP, SSID or MAC is printed (the join script redacts MACs and prints only state words).
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m12; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m1210.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
log "M1210_START uptime=$(up) kernel=$(uname -r)"
wait_up 100
log "M1210_SYS systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
log "M1210_IFACES $(nmcli -t -f DEVICE,TYPE,STATE dev 2>/dev/null | grep -E ':wifi' | paste -sd' ')"
log "M1210_PHY $(ls /sys/class/ieee80211/ 2>/dev/null | tr '\n' ' ') driver=$(cat /sys/class/ieee80211/phy0/device/driver/module/name 2>/dev/null || echo builtin)"
log "M1210_CMDLINE masks=$(tr ' ' '\n' < /proc/cmdline | grep -E '^systemd\.mask=' | sort | tr '\n' ' ')"
cat > /run/wifi_join_m1210.sh <<'WIFI'
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
redact() { sed -E 's/([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}/<mac>/g'; }
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 40 "$@" 2>&1; printf 'RC=%s\n' "$?"; }
wait_up() { while read -r up rest < /proc/uptime; do [ "${up%%.*}" -ge "$1" ] && break; sleep 1; done; }
wifidev() { nmcli -t -f DEVICE,TYPE dev 2>/dev/null | awk -F: '$2=="wifi"{print $1}' | head -n 1; }
nmstate() { printf 'nm: %s\n' "$(nmcli -t -f DEVICE,TYPE,STATE dev 2>/dev/null | grep -E ':wifi' | paste -sd' ')"; }
wait_up 120
capture uname -r
capture cat /proc/uptime
capture nmstate
i=0; ip4=; unbound=no; dev=; st=
while [ $i -lt 150 ]; do
    if [ $i -eq 30 ] && [ "$unbound" = no ]; then
        unbound=yes
        nmcli -t -f UUID,TYPE con show | awk -F: '$2=="802-11-wireless"{print $1}' | while read -r u; do
            b=$(nmcli -g connection.interface-name con show "$u")
            printf 'profile %s interface-name=%s -> temporary unbind rc=' "${u%%-*}" "${b:-none}"
            nmcli con modify --temporary uuid "$u" connection.interface-name "" ; echo "$?"
        done
        nmcli dev wifi rescan >/dev/null 2>&1
    fi
    dev=$(wifidev)
    if [ -n "$dev" ]; then
        st=$(nmcli -t -f DEVICE,STATE dev | awk -F: -v d="$dev" '$1==d{print $2}')
        ip4=$(ip -4 -o addr show dev "$dev" 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -n 1)
        [ "$st" = connected ] && [ -n "$ip4" ] && break
    fi
    sleep 1; i=$((i + 1))
done
printf '\nM1210_WIFI_JOIN uptime=%s dev=%s state=%s ip_present=%s waited=%ss unbound=%s\n' \
    "$(cut -d' ' -f1 /proc/uptime)" "${dev:-none}" "${st:-none}" "$([ -n "$ip4" ] && echo yes || echo no)" "$i" "$unbound"
nmstate
if [ -n "$ip4" ]; then
    gw=$(ip route show default dev "$dev" 2>/dev/null | awk '{print $3; exit}')
    if [ -n "$gw" ] && ping -c 3 -W 2 "$gw" >/dev/null 2>&1; then
        echo "M1210_WIFI_PING gateway ok (address not printed)"
    else
        echo "M1210_WIFI_PING gateway failed or unknown"
    fi
    iw dev "$dev" link 2>/dev/null | grep -E 'freq|bitrate|signal' | sed 's/^[[:space:]]*//'
else
    capture sh -c "iw dev ${dev:-wlan0} scan 2>&1 | grep -c '^BSS'"
    capture nmstate
fi
printf '\nM1210_WIFI_END\n'
dmesg | grep -i -E 'scsc|slsi|wlan0|swlan0|cfg80211' | tail -n 20 | redact
printf '\nM1210_WIFI_DONE\n'
WIFI
chmod +x /run/wifi_join_m1210.sh
sh /run/wifi_join_m1210.sh 2>&1 | sed -n "1,60p" | tee -a "$OUT"
log "M1210_END faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops')"
log "M1210_DONE uptime=$(up)"
