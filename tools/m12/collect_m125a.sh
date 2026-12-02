#!/bin/sh
# M12.5 A: USB-C / laptop detection through the read-only SM5713 driver (M12.5).
# With the phone plugged into the laptop, the new 'usb' supply must report online=1 and an SDP/CDP type, while 'ac'
# must NOT claim mains (the UD7 defect at the power-supply level). Also records what usb-moded sees (the runtime still
# carries its one-boot -f -r override; removing it is the next M12.5 step). Read-only; started detached by run_m125a.sh.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
mask() { sed -E 's/[0-9]{10,}/<digits>/g'; }
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1 | mask; printf 'RC=%s\n' "$?"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP' || true; }
p() { cat "/sys/class/power_supply/$1/$2" 2>/dev/null; }
usnap() {
    printf 'T=%s usb_online=%s usb_type=%s usb_status=%s ac=%s batt=%s cap=%s v=%s i=%s udc=%s\n' "$(up)" \
        "$(p usb online)" "$(p usb usb_type)" "$(p usb status)" "$(p ac online)" "$(p battery status)" \
        "$(p battery capacity)" "$(p battery voltage_now)" "$(p battery current_now)" \
        "$(cat /sys/class/udc/*/state 2>/dev/null | head -n 1)"
}
printf 'M125A_START uptime=%s\n' "$(up)"
wait_up 120
capture cat /proc/uptime
printf '\nM125A_SUPPLIES\n'
capture sh -c 'for d in /sys/class/power_supply/*; do printf "%s:%s " "${d##*/}" "$(cat $d/type 2>/dev/null)"; done; echo'
printf '\nM125A_USB_SUPPLY\n'
for f in type online present status usb_type voltage_now current_now; do [ -e "/sys/class/power_supply/usb/$f" ] && printf '%s=%s\n' "$f" "$(p usb $f)"; done
printf 'ac_online=%s\n' "$(p ac online)"
printf '\nM125A_BATTERY\n'
for f in status capacity voltage_now current_now temp; do [ -e "/sys/class/power_supply/battery/$f" ] && printf '%s=%s\n' "$f" "$(p battery $f)"; done
printf '\nM125A_UDC\n'
capture sh -c 'ls /sys/class/udc/ 2>&1; for u in /sys/class/udc/*; do [ -e "$u/state" ] && printf "%s state=%s\n" "${u##*/}" "$(cat $u/state)"; done; ip -br addr show usb0 2>&1'
printf '\nM125A_USBMODED\n'
capture systemctl show usb-moded.service -p ActiveState -p SubState -p NRestarts
capture sh -c 'ls -l /run/usb-moded/ 2>&1; cat /run/usb-moded/*.conf 2>/dev/null | head -n 6'
capture sh -c 'journalctl -b -u usb-moded --no-pager -o cat 2>/dev/null | tail -n 15'
printf '\nM125A_UPOWER\n'
capture sh -c 'runuser -u phablet -- env XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus upower -e 2>&1 | head -n 6'
printf '\nM125A_DRIVER\n'
capture sh -c 'dmesg | grep -a -E "sm5713|power_supply|dwc3|usb" | tail -n 20'
printf '\nM125A_STATE_120\n'
capture systemctl show -p SystemState -p NFailedUnits
printf 'faults=%s\n' "$(faults)"
printf '\nM125A_SOAK\n'
prev=""; i=0
while [ "$(up)" -lt 300 ]; do
    cur=$(usnap | sed -E 's/^T=[0-9]+ //')
    if [ "$cur" != "$prev" ]; then usnap; prev="$cur"; fi
    i=$((i + 1)); if [ $((i % 12)) -eq 0 ]; then printf 'T=%s heartbeat %s\n' "$(up)" "$cur"; fi
    sleep 15
done
printf '\nM125A_STATE_END\n'
usnap
capture systemctl show -p SystemState -p NFailedUnits
v=$(amixer -c 0 cget "name=TFA Calibration" 2>/dev/null | sed -n 's/^ *: values=//p')
[ -n "$v" ] && [ -s /run/m125a-expect ] && [ "$v" = "$(cat /run/m125a-expect)" ] && echo "M125A_CALIBRATION matches the stock record (value not printed)" || echo "M125A_CALIBRATION DIFFERS or unreadable"
echo "M125A_FAULTS=$(faults)"
rm -f /run/m125a-expect
printf '\nM125A_DONE uptime=%s\n' "$(up)"
