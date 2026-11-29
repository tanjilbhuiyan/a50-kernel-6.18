#!/bin/sh
# M11.2 boot test M2s (M2r + DT /firmware/android/boot_devices so ueventd creates /dev/block/by-name): the Shannon modem interface (modem_v1) on 6.18 (started detached by run_m112m2s.sh).
# One variable vs M1: SEC_SIPC_MODEM_IF/SEC_MODEM_SS310AP + the stock mif_pdata DT node. The vendor cbd (cpboot-daemon,
# started by the Android container) will open /dev/umts_boot0 and try to boot the CP (EL3 SMC 0x82000700). Without
# the ADR-0011 EFS RAM copy (M3), NV validation is expected to fail; the CP is not expected online. Read-only:
# nodes, net interfaces, probe/boot kernel lines, cbd/rild state and fds, CP state, faults, regressions, calibration.
# Privacy: any run of 14+ digits (IMEI/IMSI/ICCID-like) is masked on the phone before it reaches the log.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
mask() { sed -E 's/[0-9]{14,}/<digits>/g'; }
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1 | mask; printf 'RC=%s\n' "$?"; }
wait_up() { while read -r up rest < /proc/uptime; do [ "${up%%.*}" -ge "$1" ] && break; sleep 1; done; }
la() { capture lxc-attach -n android -- /system/bin/sh -c "$1"; }
UENV="XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus"
capture uname -r
capture sh -c 'zcat /proc/config.gz 2>/dev/null | grep -E "SEC_SIPC_MODEM_IF|SEC_MODEM_SS310AP|MCU_IPC=|SHM_IPC"'
wait_up 150
capture cat /proc/uptime
printf '\nM112M2S_NODES\n'
capture sh -c 'ls -l /dev/umts* /dev/multipdp* 2>&1; ip -br link | grep -E "rmnet|umts"'
printf '\nM112M2S_KERNEL\n'
capture sh -c "dmesg | grep -a -i -E 'mif:|modem|cp_|shmem|mcu_ipc|ss310|s337|smc|pmucal|return_value|NV|boot0|ramdump|crash' | grep -v -i -E 'mali|camera' | head -n 150"
capture sh -c 'grep -i -E "mailbox|mif|modem" /proc/interrupts'
printf '\nM112M2S_USERSPACE\n'
la 'cat /proc/device-tree/firmware/android/boot_devices; echo; ls -l /dev/block/by-name/radio /dev/block/by-name/efs 2>&1; echo "by-name links: $(ls /dev/block/by-name 2>/dev/null | wc -l)"; ls -d /dev/block/platform/*/* 2>&1 | head -n 4; ls -l /dev/umts_boot0 /dev/umts_ipc0 /dev/umts_rfs0 2>&1'
la 'getprop init.svc.cpboot-daemon; getprop init.svc.ril-daemon; getprop init.svc.ril-daemon1'
la 'for n in cbd rild; do for p in $(pidof $n); do echo "== $n $p"; ls -l /proc/$p/fd 2>/dev/null | sed -n "s/.* -> //p" | grep -E "umts|multipdp|efs|radio|block" | sort -u; done; done'
la 'logcat -d -b main,system,radio -v threadtime 2>/dev/null | grep -i -E "cbd|CP boot|nv_|NV valid|shannon|modem_boot|umts_boot" | tail -n 120'
capture sh -c "dmesg | grep -a -E \"Service '(cpboot-daemon|ril-daemon|ril-daemon1)'\" | tail -n 12"
printf '\nM112M2S_REGRESSION\n'
capture systemctl show -p SystemState -p NFailedUnits
capture sh -c "timeout 15 runuser -u phablet -- env $UENV pactl list short sinks | grep -E 'primary'"
capture lxc-attach -n android -- /system/bin/getprop init.svc.vendor.audio-hal
v=$(amixer -c 0 cget "name=TFA Calibration" 2>/dev/null | sed -n 's/^ *: values=//p')
[ -n "$v" ] && [ -s /run/m112m2s-expect ] && [ "$v" = "$(cat /run/m112m2s-expect)" ] && echo "M112M2S_CALIBRATION matches the stock record (value not printed)" || echo "M112M2S_CALIBRATION DIFFERS or unreadable"
capture sh -c 'nmcli -t -f DEVICE,STATE dev | head -n 6; ls /sys/class/bluetooth'
capture sh -c "dmesg | grep -c -E 'Unable to handle|SError|Internal error|BUG:|WARNING:'"
capture sh -c "dmesg | grep -a -E 'Unable to handle|SError|Internal error|BUG:|WARNING:' | head -n 20"
rm -f /run/m112m2s-expect
printf '\nM112M2S_DONE\n'
