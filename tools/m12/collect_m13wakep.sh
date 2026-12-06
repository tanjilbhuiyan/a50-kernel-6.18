#!/bin/sh
# Exercise the device/noirq suspend callbacks with the platform test level.
set -eu
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
test_level=/sys/power/pm_test
state=/sys/power/state

read -r uptime rest < /proc/uptime
[ "${uptime%%.*}" -lt 200 ]
grep -q '\[none\]' "$test_level"
grep -qw platform "$test_level"
grep -qw freeze "$state"
mask_before=$(busybox devmem 0x11860650 32)
printf 'ALIVE_MASK_BEFORE=%s\n' "$mask_before"
grep -i 'gpio-keys' /proc/interrupts || true

restore() { printf 'none\n' > "$test_level"; }
trap restore EXIT
trap 'exit 1' HUP INT TERM
printf 'platform\n' > "$test_level"
grep -q '\[platform\]' "$test_level"
printf 'freeze\n' > "$state"
restore
mask_after=$(busybox devmem 0x11860650 32)
printf 'ALIVE_MASK_AFTER=%s\n' "$mask_after"
printf 'POWER_KEY_MASK_BIT15=%s\n' "$(( (mask_after >> 15) & 1 ))"
mask_programmed=$(dmesg | sed -n 's/.*Setting external wakeup interrupt mask: \(0x[[:xdigit:]]*\).*/\1/p' | tail -1)
printf 'ALIVE_MASK_PROGRAMMED=%s\n' "$mask_programmed"
dmesg | grep -E 'pm_test|suspend test|Setting external wakeup interrupt mask|suspend exit|suspend entry' | tail -24
systemctl show -p SystemState -p NFailedUnits -p NJobs
findmnt -no TARGET,OPTIONS /userdata
test -n "$mask_programmed"
test "$((mask_after))" -eq "$((mask_programmed))"
test "$(( (mask_after >> 15) & 1 ))" -eq 0
printf 'M13WAKEP_DONE\n'
