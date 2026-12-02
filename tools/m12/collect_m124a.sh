#!/bin/sh
# M12.4 A: read-only SM5713 battery reporting on 6.18.
#  * battery/ac supplies present with the standard properties; values within the stock ranges
#    (stock 2026-12-03: capacity 90 %, 4.354 V, 30.3 C, Charging on the wall charger);
#  * upower sees the battery and its state;
#  * charge progress and the owner's wall-charger plug/unplug are sampled every 15 s (status/online transitions);
#  * multi-user, no failed units, no faults, 900 s dump; EFS hash and calibration unchanged.
# Read-only. Started detached by run_m124a.sh; output /run/m124a-live.txt.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
mask() { sed -E 's/[0-9]{10,}/<digits>/g'; }
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1 | mask; printf 'RC=%s\n' "$?"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP' || true; }
B=/sys/class/power_supply/battery
snap() {
    printf 'T=%s cap=%s v=%s i=%s t=%s st=%s ac=%s\n' "$(up)" \
        "$(cat $B/capacity 2>/dev/null)" "$(cat $B/voltage_now 2>/dev/null)" "$(cat $B/current_now 2>/dev/null)" \
        "$(cat $B/temp 2>/dev/null)" "$(cat $B/status 2>/dev/null)" "$(cat /sys/class/power_supply/ac/online 2>/dev/null)"
}

printf 'M124A_START uptime=%s\n' "$(up)"
wait_up 120
capture cat /proc/uptime
printf '\nM124A_SUPPLIES\n'
capture sh -c 'for d in /sys/class/power_supply/*; do printf "%s:%s " "${d##*/}" "$(cat $d/type 2>/dev/null)"; done; echo'
capture sh -c 'ls /sys/class/power_supply/battery/ | tr "\n" " "; echo'
printf '\nM124A_BATTERY\n'
for f in type present status capacity capacity_level health technology voltage_now current_now temp charge_full \
         charge_counter power_now; do [ -e "$B/$f" ] && printf '%s=%s\n' "$f" "$(cat $B/$f)"; done
printf 'ac_online=%s\n' "$(cat /sys/class/power_supply/ac/online 2>/dev/null)"
printf '\nM124A_DRIVER\n'
capture sh -c 'dmesg | grep -a -E "sm5713|power_supply" | tail -n 12'
printf '\nM124A_UPOWER\n'
capture sh -c 'runuser -u phablet -- env XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus upower -e 2>&1 | head -n 8'
capture sh -c 'runuser -u phablet -- env XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus sh -c "upower -e | grep -i battery | head -n 1 | xargs -r upower -i" 2>&1 | grep -E "state|percentage|capacity|voltage|energy|time to|present|technology" | head -n 10'
printf '\nM124A_STATE_120\n'
capture systemctl show -p SystemState -p NFailedUnits
printf 'faults=%s\n' "$(faults)"
v=$(amixer -c 0 cget "name=TFA Calibration" 2>/dev/null | sed -n 's/^ *: values=//p')
[ -n "$v" ] && [ -s /run/m124a-expect ] && [ "$v" = "$(cat /run/m124a-expect)" ] && echo "M124A_CALIBRATION matches the stock record (value not printed)" || echo "M124A_CALIBRATION DIFFERS or unreadable"
h1=$(sha256sum /dev/sda3 2>/dev/null | cut -d' ' -f1)
printf '\nM124A_SOAK (owner: unplug and replug the wall charger once)\n'
prev=""; i=0
while [ "$(up)" -lt 780 ]; do
    cur=$(snap | sed -E 's/^T=[0-9]+ //')
    if [ "$cur" != "$prev" ]; then snap; prev="$cur"; fi
    i=$((i + 1)); if [ $((i % 20)) -eq 0 ]; then printf 'T=%s heartbeat %s\n' "$(up)" "$cur"; fi
    sleep 15
done
printf '\nM124A_STATE_END\n'
snap
capture systemctl show -p SystemState -p NFailedUnits
h2=$(sha256sum /dev/sda3 2>/dev/null | cut -d' ' -f1)
[ -n "$h1" ] && [ "$h1" = "$h2" ] && echo "M124A_EFS_HASH equal across the session (value not printed)" || echo "M124A_EFS_HASH differs or unreadable"
echo "M124A_FAULTS=$(faults)"
rm -f /run/m124a-expect
printf '\nM124A_DONE uptime=%s\n' "$(up)"
