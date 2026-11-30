#!/bin/sh
# M12.2 read-only stock baseline (4.14 only; run as root over Wi-Fi by the owner's session). Lists and reads only:
# power_supply properties, Samsung battery/charger sysfs, suspend stats and wakeup sources, cpufreq/devfreq, clock
# summary for the PERI/CMGP parents, thermal, USB-C/MUIC/CCIC state, the Android health view and the stock DT nodes.
# No writes, no state changes; the cable states (battery / wall charger / laptop USB-C) are changed by the owner.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 4.14.194*) ;; *) echo "not stock"; exit 1;; esac
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1; printf 'RC=%s\n' "$?"; }
val() { printf '%s=%s\n' "$1" "$(cat "$1" 2>/dev/null)"; }

printf 'M122_STOCK uptime=%s\n' "$(cut -d' ' -f1 /proc/uptime)"
capture uname -r

printf '\nM122_POWER_SUPPLY\n'
for d in /sys/class/power_supply/*; do
    [ -e "$d" ] || continue
    printf '== %s\n' "${d##*/}"
    for f in type online present status capacity capacity_level health technology voltage_now voltage_max voltage_min \
             current_now current_max charge_now charge_full charge_counter charge_full_design energy_now energy_full \
             temp temp_ambient power_now time_to_full_now manufacturer model_name serial_number scope; do
        [ -e "$d/$f" ] && val "$d/$f"
    done
done

printf '\nM122_SAMSUNG_BATTERY_SYSFS (names + values)\n'
for d in /sys/class/power_supply/battery /sys/class/power_supply/ac /sys/class/power_supply/usb /sys/class/power_supply/otg; do
    [ -d "$d" ] || continue
    printf '== %s: %s\n' "$d" "$(ls "$d" | tr '\n' ' ')"
done
printf '\nM122_CHARGER_STATE\n'
for f in battery_type charging_type input_suspend charging_enabled current_max voltage_max constant_charge_current \
         constant_charge_voltage fg_voltage fg_current fg_soc fg_temperature fg_cycle siop_level siop_status; do
    [ -e "/sys/class/power_supply/battery/$f" ] && val "/sys/class/power_supply/battery/$f"
done

printf '\nM122_SUSPEND\n'
val /sys/power/state
val /sys/power/autosleep
for f in /sys/power/suspend_stats/*; do [ -e "$f" ] && val "$f"; done
capture sh -c 'cat /sys/kernel/debug/suspend_stats 2>/dev/null | head -n 20'
printf '\nM122_WAKEUP_SOURCES\n'
capture sh -c 'for s in /sys/class/wakeup/wakeup*; do [ -e "$s/name" ] || continue; printf "%s active=%s events=%s total_time_ms=%s\n" "$(cat $s/name)" "$(cat $s/active_count 2>/dev/null)" "$(cat $s/event_count 2>/dev/null)" "$(cat $s/total_time_ms 2>/dev/null)"; done | sort'
capture sh -c 'grep -E "^(name|active_since|event_count|wakeup_count|expire_count|active_count|total_time|max_time)" /sys/kernel/debug/wakeup_sources 2>/dev/null | head -n 5'
capture sh -c 'cat /sys/kernel/debug/wakeup_sources 2>/dev/null | awk "NR==1 || /key|hall|pmic|muic|ccic|charger|rtc|modem|wlbt|scsc/" | cut -c1-160 | head -n 25'

printf '\nM122_CPUFREQ\n'
capture sh -c 'for c in /sys/devices/system/cpu/cpu[0-9]*; do [ -e "$c/cpufreq/scaling_cur_freq" ] || continue; printf "%s cur=%s max=%s gov=%s drv=%s\n" "${c##*/}" "$(cat $c/cpufreq/scaling_cur_freq)" "$(cat $c/cpufreq/scaling_max_freq)" "$(cat $c/cpufreq/scaling_governor)" "$(cat $c/cpufreq/scaling_driver 2>/dev/null)"; done'
capture sh -c 'cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_available_frequencies 2>/dev/null | cut -c1-200'
printf '\nM122_DEVFREQ\n'
capture sh -c 'for d in /sys/class/devfreq/*; do printf "%s cur=%s gov=%s min=%s max=%s\n" "${d##*/}" "$(cat $d/cur_freq 2>/dev/null)" "$(cat $d/governor 2>/dev/null)" "$(cat $d/min_freq 2>/dev/null)" "$(cat $d/max_freq 2>/dev/null)"; done'
printf '\nM122_THERMAL\n'
capture sh -c 'for z in /sys/class/thermal/thermal_zone*; do [ -e "$z/temp" ] && printf "%s %s=%s\n" "${z##*/}" "$(cat $z/type)" "$(cat $z/temp)"; done'

printf '\nM122_CLOCKS (PERI/CMGP parents)\n'
capture sh -c 'grep -iE "cmu_peri|cmu_cmgp|cmu_fsys0|peri|cmgp" /sys/kernel/debug/clk/clk_summary 2>/dev/null | head -n 40'
printf '\nM122_USBC_MUIC\n'
capture sh -c 'ls /sys/class/typec 2>&1; for t in /sys/class/typec/port*; do [ -e "$t" ] || continue; printf "%s data_role=%s power_role=%s vbus=%s\n" "${t##*/}" "$(cat $t/data_role 2>/dev/null)" "$(cat $t/power_role 2>/dev/null)" "$(cat $t/vbus_vnow 2>/dev/null)"; done'
capture sh -c 'ls -d /sys/devices/platform/*muic* /sys/devices/platform/*ccic* 2>/dev/null; ls /sys/class/sec 2>/dev/null | head -n 20'
capture sh -c 'for f in /sys/class/sec/switch/* /sys/class/sec/usb_notifier/*; do [ -f "$f" ] && printf "%s=%s\n" "$f" "$(cat $f 2>/dev/null)"; done 2>/dev/null | head -n 20'

printf '\nM122_DT_NODES\n'
capture sh -c 'for n in sm5713@49 usbpd-5713@33 sm5713-fuelgauge sec-battery exynos-pm exynos-powermode; do p=$(find /proc/device-tree -maxdepth 3 -name "$n" 2>/dev/null | head -n 1); echo "$n -> ${p:-absent}"; done'
capture sh -c 'p=$(find /proc/device-tree -maxdepth 3 -name "sm5713@49" 2>/dev/null | head -n 1); [ -n "$p" ] && tr -c "[:print:]\n" " " < "$p/compatible"; echo'

printf '\nM122_ANDROID_HEALTH\n'
capture sh -c 'lxc-attach -n android -- dumpsys battery 2>&1 | head -n 30'
capture sh -c 'lxc-attach -n android -- getprop | grep -i -E "health|charger" | head -n 10'

printf '\nM122_DONE uptime=%s\n' "$(cut -d' ' -f1 /proc/uptime)"
