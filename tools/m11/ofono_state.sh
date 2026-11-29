#!/bin/sh
# M11.3: allowlisted ofono state (read-only). Prints ONLY these properties, never identifiers:
#   modem Powered/Online/Lockdown/Emergency/Type, interface names; SimManager Present/PinRequired;
#   NetworkRegistration Status/Technology/Name/Strength; ConnectionManager Attached/Bearer/Powered; call/SMS states.
# Never printed: Serial (IMEI), SubscriberIdentity (IMSI), CardIdentifier (ICCID), numbers, cell/location, SMS text.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
pick() { grep -o -E "'($1)': <[^<>]*>" | sed -E 's/[0-9]{10,}/<digits>/g' | tr '\n' ' '; echo; }
call() { timeout 10 gdbus call --system --dest org.ofono --object-path "$1" --method "$2" 2>&1; }
mods=$(call / org.ofono.Manager.GetModems)
case "$mods" in *rror*) echo "ofono: $mods" | head -c 200; echo; exit 0;; esac
for m in $(echo "$mods" | grep -o -E "objectpath '/[a-z_0-9]+'" | sed -E "s/objectpath '(.*)'/\1/"); do
    echo "== modem $m"
    echo "$mods" | sed -n "s|.*objectpath '$m', {\([^)]*\)}.*|\1|p" | pick 'Powered|Online|Lockdown|Emergency|Type'
    echo "$mods" | sed -n "s|.*objectpath '$m', {\([^)]*\)}.*|\1|p" | grep -o -E "'Interfaces': <\[[^]]*\]>" | sed "s/org\.ofono\.//g"
    echo "  sim: $(call "$m" org.ofono.SimManager.GetProperties | pick 'Present|PinRequired')"
    echo "  netreg: $(call "$m" org.ofono.NetworkRegistration.GetProperties | pick 'Status|Technology|Name|Strength|Mode')"
    echo "  data: $(call "$m" org.ofono.ConnectionManager.GetProperties | pick 'Attached|Bearer|Powered|RoamingAllowed')"
    echo "  calls: $(call "$m" org.ofono.VoiceCallManager.GetCalls | grep -o -E "'State': <'[a-z]+'>" | tr '\n' ' ')"
done
