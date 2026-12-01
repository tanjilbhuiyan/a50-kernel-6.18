#!/bin/sh
# M12.2 cable-state watcher (read-only, 4.14 only): prints a line only when the power-supply tuple changes (plus a
# heartbeat every 60 s), for 5 minutes, so a short unplug/plug is captured without timing games.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 4.14.194*) ;; *) echo "not stock"; exit 1;; esac
p() { cat "/sys/class/power_supply/$1/$2" 2>/dev/null; }
line() {
    printf 'T=%s ac=%s/%s/%s usb=%s/%s/%s otg=%s ps=%s | batt=%s cap=%s v=%s i=%s chg=%s src=%s | typec=%s/%s | muic_ev=%s\n' \
        "$(cut -d' ' -f1 /proc/uptime)" \
        "$(p ac online)" "$(p ac voltage_max)" "$(p ac current_max)" \
        "$(p usb online)" "$(p usb voltage_max)" "$(p usb current_max)" \
        "$(p otg online)" "$(p ps online)" \
        "$(p battery status)" "$(p battery capacity)" "$(p battery voltage_now)" "$(p battery current_now)" \
        "$(p battery charge_type)" "$(p battery batt_charging_source)" \
        "$(cat /sys/class/typec/port0/power_role 2>/dev/null)" "$(cat /sys/class/typec/port0/data_role 2>/dev/null)" \
        "$(awk '/^muic_wake/{print $3}' /sys/kernel/debug/wakeup_sources 2>/dev/null)"
}
prev=""; i=0
printf 'M122WATCH_START uptime=%s\n' "$(cut -d' ' -f1 /proc/uptime)"
while [ $i -lt 60 ]; do
    cur=$(line | sed -E 's/^T=[0-9.]+ //; s/ v=[0-9]+ i=[0-9-]+//')
    if [ "$cur" != "$prev" ]; then line; prev="$cur"; fi
    if [ $((i % 12)) -eq 0 ]; then printf 'heartbeat i=%s ac=%s usb=%s batt=%s\n' "$i" "$(p ac online)" "$(p usb online)" "$(p battery status)"; fi
    i=$((i + 1)); sleep 5
done
printf 'M122WATCH_END\n'
