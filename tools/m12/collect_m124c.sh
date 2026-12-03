#!/bin/sh
# M12.4 C: charger control (owner-approved write path). The phone stays on the laptop cable for the whole test.
#  * driver log: "SM5713 charger control: float 4350 mV, charge 1000 mA, input 1800 mA, WDT 90 s kick every 30000 ms";
#  * every 20 s for 360 s: status, capacity, current, temperature, ac/usb online -> the capacity must NOT drop while
#    the cable is in (before the fix it did: the bootloader charger stopped once 6.18 ran);
#  * any "charging disabled:" line is recorded (no VBUS / temperature window).
# Read-only from userspace; the driver writes only the stock charger limits and the watchdog.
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
printf 'M124C_START uptime=%s\n' "$(up)"
wait_up 100
printf '\nM124C_DRIVER\n'
dmesg | grep -a -E 'sm5713|SM5713|charging disabled' | tail -n 10
printf '\nM124C_SAMPLES (owner: keep the cable in and use the phone lightly)\n'
while [ "$(up)" -lt 380 ]; do snap; sleep 20; done
printf '\nM124C_END\n'
snap
dmesg | grep -a -E 'SM5713 charger control|charging disabled' | tail -n 8
printf 'faults=%s\n' "$(faults)"
printf '\nM124C_DONE uptime=%s\n' "$(up)"
