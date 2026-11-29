#!/bin/sh
# M11.3 boot test S2 = S1 + the melfas_mip4 DT event-format fallback fix (touch). Same telephony collector;
# the owner unlocks by touch and places the call/SMS from the UI if touch works. Started detached by run_m113s2.sh.
# S7: ofono powered/online, LTE registration; the owner places one call and sends/receives one SMS while this samples.
# Privacy (allowlist): only the ofono properties in ofono_state(), call/SMS state words, D-Bus member names and RIL
# request names are printed; any 10+ digit run is masked. Never: IMEI/IMSI/ICCID, numbers, cell/location, SMS text.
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
# Signal names and allowlisted state words only (no arguments such as numbers or text).
( timeout 800 dbus-monitor --system "sender='org.ofono'" 2>/dev/null | awk -v OFS=' ' '
    /member=/ { m=$0; sub(/.*member=/,"",m); sub(/ .*/,"",m); if (m!="PropertyChanged") { "cut -d\" \" -f1 /proc/uptime" | getline t; close("cut -d\" \" -f1 /proc/uptime"); print "SIG", t, m; fflush() } next }
    /string "(pending|sent|failed|incoming|active|dialing|alerting|disconnected|held|waiting|registered|searching|denied|unregistered|roaming|lte|umts|gsm|State|Status|Technology|Attached|Online|Powered)"/ {
        s=$0; sub(/.*string "/,"",s); sub(/".*/,"",s); "cut -d\" \" -f1 /proc/uptime" | getline t; close("cut -d\" \" -f1 /proc/uptime"); print "SIGARG", t, s; fflush() }' > /run/m113s2-signals.txt ) &
wait_up 120
printf '\nM113S2_TOUCH\n'
capture sh -c "dmesg | grep -a -i -E 'mip4_ts.*(event format|Unknown event|from device tree|probe|failed)|melfas' | head -n 10; dmesg | grep -a -c 'mip4_ts.*P3 packet'"
capture sh -c "grep -E 'mip4_ts' /proc/interrupts"
printf '\nM113S2_STATE_120\n'
capture cat /proc/uptime
capture systemctl show ofono.service -p ActiveState -p NRestarts -p ExecMainStartTimestampMonotonic
lxc-attach -n android -- /system/bin/sh -c 'getprop init.svc.cpboot-daemon; getprop init.svc.ril-daemon; getprop init.svc.ril-daemon1' 2>&1
capture sh -c "dmesg | grep -a -E 'state changed|Boot up process done|cp_crash|CRASH|OFFLINE' | tail -n 8"
ofono_state 2>&1 | mask
printf '\nM113S2_READY (owner: call and SMS now)\n'
prev=""; snap=0
while [ "$(cut -d. -f1 /proc/uptime)" -lt 840 ]; do
    cur=$(ofono_state 2>&1 | grep -E "Online|netreg|calls|sim:" | sed -E "s/'Strength': <[^>]*>//" | mask | tr -s ' ' | tr '\n' '|')
    if [ "$cur" != "$prev" ]; then echo "T=$(up) $cur"; prev=$cur; fi
    case "$cur" in *"'active'"*) if [ "$snap" = 0 ]; then snap=1
        printf '\nM113S2_CALL_ACTIVE_SNAPSHOT T=%s\n' "$(up)"
        for s in /proc/asound/card0/pcm*/sub0/status; do st=$(grep -E '^state' "$s" 2>/dev/null); [ -n "$st" ] && [ "$st" != "state: CLOSED" ] && echo "$s $st"; done
        dmesg | grep -a -i -E 'abox.*(vss|call|voice|modem)|vss|voice' | tail -n 15 | mask
        timeout 10 runuser -u phablet -- env $UENV pactl list short sinks 2>&1 | head -n 6
        timeout 10 runuser -u phablet -- env $UENV pactl list short sources 2>&1 | head -n 6
        printf 'M113S2_CALL_SNAPSHOT_END\n'; fi;; esac
    sleep 3
done
printf '\nM113S2_SIGNALS\n'
cat /run/m113s2-signals.txt 2>/dev/null | mask | head -n 300
printf '\nM113S2_STATE_END\n'
capture systemctl show ofono.service -p ActiveState -p NRestarts
lxc-attach -n android -- /system/bin/sh -c 'getprop init.svc.cpboot-daemon; getprop init.svc.ril-daemon; getprop init.svc.ril-daemon1' 2>&1
capture sh -c "dmesg | grep -a -E \"Service '(cpboot-daemon|ril-daemon|ril-daemon1)'\" | tail -n 10"
capture sh -c "dmesg | grep -a -E 'state changed|cp_crash|CRASH|OFFLINE|silent reset' | tail -n 10"
ofono_state 2>&1 | mask
printf '\nM113S2_RIL\n'
lxc-attach -n android -- /system/bin/sh -c 'logcat -d -b radio 2>/dev/null | grep -o -E "RIL_(REQUEST|UNSOL)_[A-Z0-9_]+|(REQUEST|UNSOL)_[A-Z0-9_]+ *(error|fail)[a-z]*" | sort | uniq -c | sort -rn | head -n 60' 2>&1
capture sh -c "journalctl -b -u ofono --no-pager -o cat | grep -a -i -E 'error|fail|warn|binder|radio|slot' | grep -v -i -E 'imei|imsi|iccid|msisdn|number' | tail -n 40"
printf '\nM113S2_TOUCH_END\n'
capture sh -c "dmesg | grep -a -i -E 'mip4_ts.*(event format|Unknown event|from device tree|probe|failed)|melfas' | head -n 10; dmesg | grep -a -c 'mip4_ts.*P3 packet'"
capture sh -c "grep -E 'mip4_ts' /proc/interrupts"
printf '\nM113S2_REGRESSION\n'
capture systemctl --failed --no-legend --plain
capture systemctl show -p SystemState -p NFailedUnits
capture lxc-attach -n android -- /system/bin/getprop init.svc.vendor.audio-hal
v=$(amixer -c 0 cget "name=TFA Calibration" 2>/dev/null | sed -n 's/^ *: values=//p')
[ -n "$v" ] && [ -s /run/m113s2-expect ] && [ "$v" = "$(cat /run/m113s2-expect)" ] && echo "M113S2_CALIBRATION matches the stock record (value not printed)" || echo "M113S2_CALIBRATION DIFFERS or unreadable"
capture sh -c "dmesg | grep -a -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic' | head -n 20"
h2=$(sha256sum /dev/sda3 2>/dev/null | cut -d' ' -f1)
[ -n "$h1" ] && [ "$h1" = "$h2" ] && echo "M113S2_EFS_HASH equal across the session (value not printed)" || echo "M113S2_EFS_HASH differs or unreadable"
rm -f /run/m113s2-expect
printf '\nM113S2_DONE\n'
