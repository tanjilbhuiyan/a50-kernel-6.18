#!/bin/sh
# M11.4 S7 (M11 DoD): the M11.3 modem stack with bluebinder.service disabled by a runtime mask instead of the M5
# built-in command-line mask. Started detached by run_m114s7.sh.
# Checks: built-in mask words, the runtime mask link, bluebinder inactive without restarts, ofono/modem state,
# multi-user and audio/Wi-Fi/Bluetooth/input/userdata regression, calibration, EFS hash. No owner interaction needed.
# Privacy (allowlist): only the ofono properties in ofono_state(), state words and D-Bus member names are printed;
# any 10+ digit run is masked. Never: IMEI/IMSI/ICCID, numbers, cell/location, SMS text.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
mask() { sed -E 's/[0-9]{10,}/<digits>/g'; }
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1 | mask; printf 'RC=%s\n' "$?"; }
wait_up() { while read -r up rest < /proc/uptime; do [ "${up%%.*}" -ge "$1" ] && break; sleep 1; done; }
up() { cut -d' ' -f1 /proc/uptime; }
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
        echo "$mods" | sed -n "s|.*objectpath '$m', {\([^)]*\)}.*|\1|p" | grep -o -E "'Interfaces': <\[[^]]*\]>" | sed "s/org\.ofono\.//g"
        echo "  sim: $(call "$m" org.ofono.SimManager.GetProperties | pick 'Present|PinRequired')"
        echo "  netreg: $(call "$m" org.ofono.NetworkRegistration.GetProperties | pick 'Status|Technology|Name|Strength|Mode')"
        echo "  data: $(call "$m" org.ofono.ConnectionManager.GetProperties | pick 'Attached|Bearer|Powered|RoamingAllowed')"
        echo "  calls: $(call "$m" org.ofono.VoiceCallManager.GetCalls | grep -o -E "'State': <'[a-z]+'>" | tr '\n' ' ')"
    done
}
bluebinder_state() {
    systemctl show bluebinder.service -p Id -p LoadState -p UnitFileState -p ActiveState -p SubState -p NRestarts 2>&1
    printf 'runtime_mask_link=%s\n' "$(readlink /run/systemd/system/bluebinder.service 2>&1)"
}
mask_words() { tr ' ' '\n' < /proc/cmdline | grep -E '^systemd\.mask=' | sort | tr '\n' ' '; echo; }

wait_up 120
printf '\nM114S7_STATE_120\n'
capture cat /proc/uptime
printf '\nM114S7_CMDLINE\n'
printf 'mask_words=%s\n' "$(mask_words)"
if tr ' ' '\n' < /proc/cmdline | grep -q '^systemd\.mask=bluebinder.service$'; then
    echo "M114S7_BUILTIN_BLUEBINDER_MASK=present"
else
    echo "M114S7_BUILTIN_BLUEBINDER_MASK=absent"
fi
printf '\nM114S7_BLUEBINDER\n'
bluebinder_state
capture sh -c "journalctl -b -u bluebinder --no-pager -o cat | tail -n 5"
printf '\nM114S7_MODEM\n'
capture systemctl show ofono.service -p Id -p LoadState -p UnitFileState -p ActiveState -p NRestarts
lxc-attach -n android -- /system/bin/sh -c 'getprop init.svc.cpboot-daemon; getprop init.svc.ril-daemon; getprop init.svc.ril-daemon1; getprop init.svc.vendor.audio-hal' 2>&1
capture sh -c "dmesg | grep -a -E 'state changed|Boot up process done|cp_crash|CRASH|OFFLINE|silent reset|ABOX_START_VSS' | tail -n 10"
ofono_state 2>&1 | mask
printf '\nM114S7_REGRESSION\n'
capture systemctl show -p SystemState -p NFailedUnits
capture systemctl --failed --no-legend --plain
capture sh -c 'systemctl is-active multi-user.target'
capture sh -c 'runuser -u phablet -- env XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus pactl list short sinks 2>&1 | head -n 6'
capture sh -c 'runuser -u phablet -- env XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus pactl info 2>&1 | grep -E "Server String|Default Sink|Default Source"'
capture sh -c 'nmcli -t -f STATE,DEVICE device status 2>&1'
capture sh -c 'iw dev wlan0 link 2>&1 | grep -v -E "^ *(SSID|Connected to)"'
capture sh -c 'rfkill list bluetooth 2>/dev/null; ls /sys/class/bluetooth 2>&1'
capture sh -c 'timeout 15 bluetoothctl list 2>&1; timeout 15 bluetoothctl show 2>&1 | grep -E "Powered|Discovering"'
capture sh -c 'systemctl show bluetooth.service -p ActiveState -p SubState -p NRestarts'
capture sh -c 'findmnt -no TARGET,OPTIONS /userdata; ls /dev/input'
capture sh -c "dmesg | grep -a -c 'mip4_ts.*P3 packet'; grep -E 'mip4_ts' /proc/interrupts | head -n 2"
capture sh -c "dmesg | grep -a -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic' | head -n 20"
v=$(amixer -c 0 cget "name=TFA Calibration" 2>/dev/null | sed -n 's/^ *: values=//p')
[ -n "$v" ] && [ -s /run/m114s7-expect ] && [ "$v" = "$(cat /run/m114s7-expect)" ] && echo "M114S7_CALIBRATION matches the stock record (value not printed)" || echo "M114S7_CALIBRATION DIFFERS or unreadable"
h2=$(sha256sum /dev/sda3 2>/dev/null | cut -d' ' -f1)
[ -n "$h1" ] && [ "$h1" = "$h2" ] && echo "M114S7_EFS_HASH equal across the session (value not printed)" || echo "M114S7_EFS_HASH differs or unreadable"
printf '\nM114S7_SOAK\n'
prev=""; bad=0
while [ "$(up)" -lt 600 ]; do
    cur="$(tr ' ' '\n' < /proc/cmdline | grep -c '^systemd\.mask=bluebinder.service$') $(bluebinder_state 2>/dev/null | tr '\n' ' ') $(ofono_state 2>&1 | grep -E 'Online|netreg|calls|sim:' | sed -E "s/'Strength': <[^>]*>//" | mask | tr -s ' ' | tr '\n' '|')"
    if [ "$cur" != "$prev" ]; then echo "T=$(up) $cur"; prev="$cur"; fi
    if dmesg | grep -q -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic'; then bad=1; break; fi
    sleep 15
done
echo "M114S7_FAULT=$bad"
printf '\nM114S7_STATE_END\n'
bluebinder_state
capture systemctl show -p SystemState -p NFailedUnits
capture sh -c 'systemctl is-active multi-user.target'
ofono_state 2>&1 | mask
rm -f /run/m114s7-expect
printf '\nM114S7_DONE\n'
