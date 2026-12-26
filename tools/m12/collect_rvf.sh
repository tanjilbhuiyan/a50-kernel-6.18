#!/bin/sh
# rvf: result of the USB controller check (tools/review/usb_udc_check.sh). Read-only.
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
echo "M16RVF_START uptime=$(cut -d. -f1 /proc/uptime)"
dmesg | grep -a -E 'A50USB|LDO|s2mpu09|dwc3|usbdrd|udc'
for u in /sys/class/udc/*; do echo "UDC ${u##*/} $(cat "$u/state")"; done
for d in /userdata/a50-usb/*/; do [ -d "$d" ] && { echo "SAVED $d"; cat "$d/state-before.txt" "$d/result.txt"; grep -a -E 'dwc3|usbdrd|13200000|131d0000' "$d/dmesg-before.txt"; }; done
echo "M16RVF_DONE uptime=$(cut -d. -f1 /proc/uptime)"
