#!/bin/sh
# M12.5 C: cable/role transition test. Joins Wi-Fi (the M9.4/A50 procedure: stock profiles are bound to swlan0, the
# binding is dropped in NetworkManager memory only) so the USB cable can be moved to the wall charger while the
# collector keeps reporting, then samples usb/ac/battery/udc every 10 s until 380 s.
# The owner: unplug USB -> wall charger for ~30 s -> replug USB (the dump at 420 s needs the cable for the rollback).
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
mask() { sed -E 's/[0-9]{10,}/<digits>/g'; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP' || true; }
p() { cat "/sys/class/power_supply/$1/$2" 2>/dev/null; }
wifidev() { nmcli -t -f DEVICE,TYPE dev 2>/dev/null | awk -F: '$2=="wifi"{print $1}' | head -n 1; }
snap() {
    printf 'T=%s usb=%s/%s ac=%s batt=%s cap=%s v=%s i=%s udc=%s wifi=%s\n' "$(up)" \
        "$(p usb online)" "$(p usb usb_type)" "$(p ac online)" "$(p battery status)" "$(p battery capacity)" \
        "$(p battery voltage_now)" "$(p battery current_now)" \
        "$(cat /sys/class/udc/*/state 2>/dev/null | head -n 1)" \
        "$(ip -4 -o addr show dev "$(wifidev)" 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -n 1)"
}
printf 'M125C_START uptime=%s\n' "$(up)"
wait_up 100
printf '\nM125C_WIFI_JOIN\n'
i=0; unbound=no
while [ $i -lt 120 ]; do
    if [ $i -eq 20 ] && [ "$unbound" = no ]; then
        unbound=yes
        nmcli -t -f UUID,TYPE con show | awk -F: '$2=="802-11-wireless"{print $1}' | while read -r u; do
            b=$(nmcli -g connection.interface-name con show "$u")
            printf 'profile %s interface-name=%s -> temporary unbind rc=' "${u%%-*}" "${b:-none}"
            nmcli con modify --temporary uuid "$u" connection.interface-name "" ; echo "$?"
        done
        nmcli dev wifi rescan >/dev/null 2>&1
    fi
    d=$(wifidev); ip4=
    [ -n "$d" ] && ip4=$(ip -4 -o addr show dev "$d" 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -n 1)
    [ -n "$ip4" ] && break
    sleep 1; i=$((i + 1))
done
printf 'wifi dev=%s ip_present=%s waited=%ss unbound=%s\n' "${d:-none}" "$([ -n "$ip4" ] && echo yes || echo no)" "$i" "$unbound"
[ -n "$ip4" ] && echo "$ip4" > /run/m125c-ip
printf '\nM125C_TRANSITIONS (owner: unplug USB -> wall charger ~30 s -> replug USB)\n'
snap; prev=$(snap | sed -E 's/^T=[0-9]+ //')
while [ "$(up)" -lt 380 ]; do
    sleep 10
    cur=$(snap | sed -E 's/^T=[0-9]+ //')
    if [ "$cur" != "$prev" ]; then snap; prev="$cur"; fi
    [ $(( $(up) % 60 )) -lt 11 ] && printf 'T=%s heartbeat %s\n' "$(up)" "$cur"
done
printf '\nM125C_END\n'
snap
printf 'faults=%s\n' "$(faults)"
printf '\nM125C_DONE uptime=%s\n' "$(up)"
