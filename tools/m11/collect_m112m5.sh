#!/bin/sh
# M11.2 boot test M3 (M2s + I7 runtime: ADR-0011/ADR-0012 RAM copy of the nine modem EFS files at the container's
# /mnt/vendor/efs). Started detached by run_m112m5.sh. Pass: cbd passes NV validation, boots the CP (CP online),
# rild holds umts_ipc0/1 and umts_rfs0, EFS unchanged. Read-only: EFS copy outcome (names/sizes only, never contents),
# nodes, kernel modem lines, cbd/rild state and fds, CP state, faults, regressions, calibration.
# Privacy: any run of 10+ digits (IMEI/IMSI/ICCID/phone-number-like) is masked on the phone before it reaches the log;
# the EFS partition is hashed twice in RAM and only "equal"/"differs" is printed.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
mask() { sed -E 's/[0-9]{10,}/<digits>/g'; }
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1 | mask; printf 'RC=%s\n' "$?"; }
wait_up() { while read -r up rest < /proc/uptime; do [ "${up%%.*}" -ge "$1" ] && break; sleep 1; done; }
la() { capture lxc-attach -n android -- /system/bin/sh -c "$1"; }
UENV="XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus"
capture uname -r
capture sh -c 'zcat /proc/config.gz 2>/dev/null | grep -E "SEC_SIPC_MODEM_IF|SEC_MODEM_SS310AP|MCU_IPC=|SHM_IPC"'
h1=$(sha256sum /dev/sda3 2>/dev/null | cut -d' ' -f1)
wait_up 150
capture cat /proc/uptime
printf '\nM112M5_EFS\n'
capture sh -c "dmesg | grep -a 'a50-modem-efs'"
capture systemctl show a50-modem-efs.service -p ActiveState -p Result -p ExecMainStatus
capture sh -c 'findmnt -n -o TARGET,SOURCE,FSTYPE,OPTIONS /var/lib/lxc/android/rootfs/mnt/vendor/efs; grep -c " /dev/sda3 \|^/dev/sda3 " /proc/mounts'
la 'grep " /mnt/vendor/efs " /proc/self/mountinfo | cut -d" " -f5,9-; ls -la /mnt/vendor/efs | awk "{print \$1, \$3, \$4, \$5, \$NF}"'
printf '\nM112M5_BLOCK\n'
capture sh -c "journalctl -b --no-pager -o cat | grep -a 'A50M64: installed\|A50M64: radio' | tail -n 3; grep -E '^lxc.cgroup2.devices' /var/lib/lxc/android/config"
la 'ls -l /dev/block/by-name/radio /dev/block/sda16 /dev/block/sda3 /dev/block/sda 2>&1; echo "block nodes: $(ls /dev/block | wc -l)"; ls /dev/block | head -n 60 | tr "\n" " "; echo; for p in $(pidof cbd); do echo "== cbd $p"; ls -l /proc/$p/root; grep -E " /dev | /dev/block " /proc/$p/mountinfo | cut -d" " -f5,9-; done; ls -l /dev/block/by-name | head -n 8'
capture sh -c 'ls -l /dev/sda16 /dev/sda3; cat /sys/class/block/sda16/dev /sys/class/block/sda16/uevent 2>&1 | grep -v -i serial'
capture sh -c "dmesg | grep -a -E 'ueventd' | grep -v 'Cannot get SELinux label' | head -n 40"
capture sh -c "dmesg | grep -a -c 'Cannot get SELinux label'; dmesg | grep -a 'Cannot get SELinux label' | grep -a -E 'block|sda' | head -n 10"
printf '\nM112M5_NODES\n'
capture sh -c 'ls -l /dev/umts* /dev/multipdp* 2>&1; ip -br link | grep -E "rmnet|umts"'
printf '\nM112M5_KERNEL\n'
capture sh -c "dmesg | grep -a -i -E 'mif:|modem|cp_|shmem|mcu_ipc|ss310|s337|smc|pmucal|return_value|NV|boot0|ramdump|crash' | grep -v -i -E 'mali|camera' | head -n 120; echo ...; dmesg | grep -a -i -E 'mif:|modem|cp_|shmem|mcu_ipc|ss310|s337|smc|pmucal|return_value|boot0|crash|online|offline' | grep -v -i -E 'mali|camera|cbd:' | tail -n 160"
capture sh -c 'grep -i -E "mailbox|mif|modem" /proc/interrupts'
printf '\nM112M5_USERSPACE\n'
la 'cat /proc/device-tree/firmware/android/boot_devices; echo; ls -l /dev/block/by-name/radio /dev/block/by-name/efs 2>&1; echo "by-name links: $(ls /dev/block/by-name 2>/dev/null | wc -l)"; ls -d /dev/block/platform/*/* 2>&1 | head -n 4; ls -l /dev/umts_boot0 /dev/umts_ipc0 /dev/umts_rfs0 2>&1'
la 'getprop init.svc.cpboot-daemon; getprop init.svc.ril-daemon; getprop init.svc.ril-daemon1'
la 'getprop | grep -E "ril.cbd|vendor.ril.cbd|cp.boot|modem|ril.RildInit|ril.cp" | head -n 20'
la 'for n in cbd rild; do for p in $(pidof $n); do echo "== $n $p"; ls -l /proc/$p/fd 2>/dev/null | sed -n "s/.* -> //p" | grep -E "umts|multipdp|efs|radio|block" | sort -u; done; done'
la 'logcat -d -b main,system,radio -v threadtime 2>/dev/null | grep -i -E "cbd|CP boot|nv_|NV valid|shannon|modem_boot|umts_boot" | tail -n 120'
la 'logcat -d -b radio -v threadtime 2>/dev/null | grep -i -E "RADIO_POWER|RadioState|RADIO_STATE|RIL_Init|rild|CP_STATE|modem|ONLINE|OFFLINE" | grep -v -i -E "cell|lac|tac|cid|plmn|mcc|mnc|imsi|imei|iccid|msisdn|number|operator|gps|location" | tail -n 60'
capture sh -c "dmesg | grep -a -E \"Service '(cpboot-daemon|ril-daemon|ril-daemon1)'\" | tail -n 12"
printf '\nM112M5_REGRESSION\n'
capture systemctl show -p SystemState -p NFailedUnits
capture sh -c "timeout 15 runuser -u phablet -- env $UENV pactl list short sinks | grep -E 'primary'"
capture lxc-attach -n android -- /system/bin/getprop init.svc.vendor.audio-hal
v=$(amixer -c 0 cget "name=TFA Calibration" 2>/dev/null | sed -n 's/^ *: values=//p')
[ -n "$v" ] && [ -s /run/m112m5-expect ] && [ "$v" = "$(cat /run/m112m5-expect)" ] && echo "M112M5_CALIBRATION matches the stock record (value not printed)" || echo "M112M5_CALIBRATION DIFFERS or unreadable"
capture sh -c 'nmcli -t -f DEVICE,STATE dev | head -n 6; ls /sys/class/bluetooth'
capture sh -c "dmesg | grep -c -E 'Unable to handle|SError|Internal error|BUG:|WARNING:'"
capture sh -c "dmesg | grep -a -E 'Unable to handle|SError|Internal error|BUG:|WARNING:' | head -n 20"
h2=$(sha256sum /dev/sda3 2>/dev/null | cut -d' ' -f1)
[ -n "$h1" ] && [ "$h1" = "$h2" ] && echo "M112M5_EFS_HASH equal across the session (value not printed)" || echo "M112M5_EFS_HASH differs or unreadable"
rm -f /run/m112m5-expect
printf '\nM112M5_DONE\n'
