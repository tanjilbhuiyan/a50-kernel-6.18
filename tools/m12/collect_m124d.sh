#!/bin/sh
# M12.4 D: wall charger plug/unplug (same kernel as M12.4 C, no kernel change). The owner plugs a wall charger
# (5 V/3 A or PD) at T~190 and unplugs at T~310 while the collector samples the power supplies every 10 s:
#  * on battery: status Discharging, current negative;
#  * with the wall charger: ac online=1, current positive (or status Full/Not charging at 100 %), voltage ~4.35 V,
#    no "charging disabled:" reason;
#  * after unplug: ac online=0, Discharging again.
# Read-only from userspace; the driver keeps the stock charger limits and the watchdog.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP' || true; }
p() { cat "/sys/class/power_supply/$1/$2" 2>/dev/null; }
snap() {
    printf 'T=%s cap=%s st=%s i=%s v=%s t=%s ac=%s usb=%s off=%s\n' "$(up)" \
        "$(p battery capacity)" "$(p battery status)" "$(p battery current_now)" "$(p battery voltage_now)" \
        "$(p battery temp)" "$(p ac online)" "$(p usb online)" \
        "$(dmesg | grep -a -c 'charging disabled:' 2>/dev/null || echo 0)"
}
printf 'M124D_START uptime=%s\n' "$(up)"
wait_up 100
printf '\nM124D_DRIVER\n'
dmesg | grep -a -E 'sm5713|SM5713|charging disabled' | tail -n 10
printf '\nM124D_BATTERY_BASELINE (battery only)\n'
while [ "$(up)" -lt 180 ]; do snap; sleep 10; done
printf '\nM124D_PLUG_NOW owner: connect the wall charger\n'
wait_up 200
printf '\nM124D_WALL_CHARGER\n'
while [ "$(up)" -lt 300 ]; do snap; sleep 10; done
printf '\nM124D_UNPLUG_NOW owner: disconnect the wall charger\n'
wait_up 320
printf '\nM124D_AFTER_UNPLUG\n'
while [ "$(up)" -lt 400 ]; do snap; sleep 10; done
printf '\nM124D_END\n'
snap
dmesg | grep -a -E 'SM5713 charger control|charging disabled' | tail -n 8
printf 'faults=%s\n' "$(faults)"
printf '\nM124D_DONE uptime=%s\n' "$(up)"
