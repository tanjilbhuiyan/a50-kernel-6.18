#!/bin/sh
# M12.2 cable-state sampler (read-only, 4.14 only): one line every 5 s with the power-supply/typec/cable fields, so the
# owner can unplug (battery), plug into the laptop (USB-C / UD7) and return to the wall charger inside one window.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 4.14.194*) ;; *) echo "not stock"; exit 1;; esac
p() { cat "/sys/class/power_supply/$1/$2" 2>/dev/null; }
i=0
printf 'M122CABLE_START uptime=%s\n' "$(cut -d' ' -f1 /proc/uptime)"
while [ $i -lt 30 ]; do
    printf 'T=%s ac=%s/%s/%s usb=%s/%s/%s otg=%s ps=%s | batt=%s cap=%s v=%s i=%s chg_type=%s src=%s cable=%s | typec=%s/%s | muic_ev=%s\n' \
        "$(cut -d' ' -f1 /proc/uptime)" \
        "$(p ac online)" "$(p ac voltage_max)" "$(p ac current_max)" \
        "$(p usb online)" "$(p usb voltage_max)" "$(p usb current_max)" \
        "$(p otg online)" "$(p ps online)" \
        "$(p battery status)" "$(p battery capacity)" "$(p battery voltage_now)" "$(p battery current_now)" \
        "$(p battery charge_type)" "$(p battery batt_charging_source)" "$(p battery cisd_cable_data)" \
        "$(cat /sys/class/typec/port0/power_role 2>/dev/null)" "$(cat /sys/class/typec/port0/data_role 2>/dev/null)" \
        "$(awk '/^muic_wake/{print $3}' /sys/kernel/debug/wakeup_sources 2>/dev/null)"
    i=$((i + 1)); sleep 5
done
printf 'M122CABLE_END\n'
