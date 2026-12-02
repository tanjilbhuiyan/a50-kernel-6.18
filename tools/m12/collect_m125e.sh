#!/bin/sh
# M12.5 E (#3): USB re-enumeration session. The owner uses the UI for ~10 minutes while this samples, every 5 s, the
# UDC/gadget/power-supply state and the dwc3/PHY/reset message counters; the host watcher records the host-side USB
# device (devnum changes = a re-enumeration). Read-only. Output /run/m125e-live.txt.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP' || true; }
p() { cat "/sys/class/power_supply/$1/$2" 2>/dev/null; }
c() { dmesg | grep -a -c -E "$1" || true; }
udcstate() { cat /sys/class/udc/*/state 2>/dev/null | head -n 1; }
gadget() { for g in /sys/kernel/config/usb_gadget/*; do [ -e "$g/UDC" ] && tr -d '\n' < "$g/UDC"; done; }
umr() { systemctl show usb-moded.service -p NRestarts --value 2>/dev/null; }
snap() {
    printf 'T=%s udc=%s gadget=%s usb=%s/%s ac=%s batt=%s i=%s umr=%s dwc3_reset=%s reset=%s discon=%s connect=%s susp=%s\n' "$(up)" \
        "$(udcstate)" "$(gadget)" "$(p usb online)" "$(p usb usb_type)" "$(p ac online)" "$(p battery status)" \
        "$(p battery current_now)" "$(umr)" "$(c 'dwc3.*reset')" "$(c 'reset')" "$(c 'disconnect')" "$(c 'connect')" "$(c 'suspend')"
}
printf 'M125E_START uptime=%s\n' "$(up)"
wait_up 140
printf '\nM125E_STATE\n'
snap
capture() { printf '\nCMD: %s\n' "$1"; sh -c "$1" 2>&1 | sed -E 's/[0-9]{10,}/<digits>/g' | head -n 25; }
capture 'ls /sys/class/udc/; for u in /sys/class/udc/*; do printf "%s state=%s\n" "${u##*/}" "$(cat $u/state)"; done'
capture 'dmesg | grep -a -i -E "dwc3|phy|gadget|udc|usb [0-9]|reset" | tail -n 25'
printf '\nM125E_SESSION (owner: use the UI for ~10 minutes)\n'
prev=$(snap | sed -E 's/^T=[0-9]+ //')
while [ "$(up)" -lt 840 ]; do
    sleep 5
    cur=$(snap | sed -E 's/^T=[0-9]+ //')
    if [ "$cur" != "$prev" ]; then snap; prev="$cur"; fi
done
printf '\nM125E_END\n'
snap
capture 'dmesg | grep -a -i -E "dwc3|phy|gadget|udc|xhci|reset|disconnect|connect" | tail -n 60'
printf 'faults=%s\n' "$(faults)"
printf '\nM125E_DONE uptime=%s\n' "$(up)"
