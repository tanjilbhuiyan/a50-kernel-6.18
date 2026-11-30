#!/bin/sh
# M11.4 S7 same-boot rerun (S7r). collect_m114s7.sh aborted its soak loop at uptime ~121 s with
# "/run/collect_m114s7.sh: 75: [: Illegal number: 121.97": the loop compared the fractional first field of
# /proc/uptime instead of its integer part. The 120 s snapshot, the mask/bluebinder checks and the regression block of
# that run completed and passed. This rerun repeats only the soak and the closing state checks in the SAME boot, with
# the arithmetic fixed. Started detached by the host; output /run/m114s7r-live.txt.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
mask() { sed -E 's/[0-9]{10,}/<digits>/g'; }
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1 | mask; printf 'RC=%s\n' "$?"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
UENV="XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus"
h1=$(sha256sum /dev/sda3 2>/dev/null | cut -d' ' -f1)
ofono_state() {
    pick() { grep -o -E "'($1)': <[^<>]*>" | sed -E 's/[0-9]{10,}/<digits>/g' | tr '\n' ' '; echo; }
    call() { timeout 10 gdbus call --system --dest org.ofono --object-path "$1" --method "$2" 2>&1; }
    mods=$(call / org.ofono.Manager.GetModems)
    case "$mods" in *rror*) echo "ofono: $mods" | head -c 200; echo; return 0;; esac
    for m in $(echo "$mods" | grep -o -E "objectpath '/[a-z_0-9]+'" | sed -E "s/objectpath '(.*)'/\1/"); do
        echo "== modem $m"
        echo "$mods" | sed -n "s|.*objectpath '$m', {\([^)]*\)}.*|\1|p" | pick 'Powered|Online|Lockdown|Emergency|Type'
        echo "  sim: $(call "$m" org.ofono.SimManager.GetProperties | pick 'Present|PinRequired')"
        echo "  netreg: $(call "$m" org.ofono.NetworkRegistration.GetProperties | pick 'Status|Technology|Name|Strength|Mode')"
        echo "  data: $(call "$m" org.ofono.ConnectionManager.GetProperties | pick 'Attached|Bearer|Powered|RoamingAllowed')"
        echo "  calls: $(call "$m" org.ofono.VoiceCallManager.GetCalls | grep -o -E "'State': <'[a-z]+'>" | tr '\n' ' ')"
    done
}
bluebinder_state() {
    printf 'bluebinder %s\n' "$(systemctl show bluebinder.service -p LoadState -p UnitFileState -p ActiveState -p NRestarts 2>&1 | tr '\n' ' ')"
    printf 'runtime_mask_link=%s\n' "$(readlink /run/systemd/system/bluebinder.service 2>&1)"
}
printf 'M114S7R_START uptime=%s\n' "$(up)"
wait_up 200
fail=0
prev=""; tick=0
while [ "$(up)" -lt 780 ]; do
    cur="cmdline_bluebinder_masks=$(tr ' ' '\n' < /proc/cmdline | grep -c '^systemd\.mask=bluebinder.service$') $(bluebinder_state 2>/dev/null | tr '\n' ' ') $(systemctl show -p SystemState -p NFailedUnits | tr '\n' ' ') $(ofono_state 2>&1 | grep -E 'Online|netreg|calls|sim:' | sed -E "s/'Strength': <[^>]*>//" | mask | tr -s ' ' | tr '\n' '|')"
    if [ "$cur" != "$prev" ]; then printf 'T=%s %s\n' "$(up)" "$cur"; prev="$cur"; fi
    tick=$((tick + 1))
    if [ $((tick % 3)) -eq 0 ]; then printf 'T=%s heartbeat SystemState=%s failed=%s\n' "$(up)" \
        "$(systemctl show -p SystemState --value)" "$(systemctl show -p NFailedUnits --value)"; fi
    if dmesg | grep -q -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic'; then fail=1; break; fi
    sleep 20
done
printf '\nM114S7R_STATE_END uptime=%s fault=%s\n' "$(up)" "$fail"
bluebinder_state
capture systemctl show -p SystemState -p NFailedUnits
capture systemctl --failed --no-legend --plain
capture sh -c 'systemctl is-active multi-user.target ofono.service bluetooth.service'
ofono_state 2>&1 | mask
capture sh -c 'runuser -u phablet -- env XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus pactl list short sinks 2>&1 | head -n 4'
capture sh -c 'findmnt -no TARGET,OPTIONS /userdata; ls /dev/input; ls /sys/class/bluetooth'
capture sh -c "dmesg | grep -a -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic' | head -n 20"
v=$(amixer -c 0 cget "name=TFA Calibration" 2>/dev/null | sed -n 's/^ *: values=//p')
[ -n "$v" ] && [ -s /run/m114s7r-expect ] && [ "$v" = "$(cat /run/m114s7r-expect)" ] && echo "M114S7R_CALIBRATION matches the stock record (value not printed)" || echo "M114S7R_CALIBRATION DIFFERS or unreadable"
h2=$(sha256sum /dev/sda3 2>/dev/null | cut -d' ' -f1)
[ -n "$h1" ] && [ "$h1" = "$h2" ] && echo "M114S7R_EFS_HASH equal across the rerun (value not printed)" || echo "M114S7R_EFS_HASH differs or unreadable"
rm -f /run/m114s7r-expect
printf '\nM114S7R_DONE\n'
