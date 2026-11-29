#!/bin/sh
# M11.2 boot test M1: Shannon modem mailbox (mcu_ipc) and CP shared memory (shm_ipc) on 6.18 (started detached by
# run_m112m1.sh). One variable vs C6: CONFIG_MCU_IPC/SHM_IPC + their DT nodes. Read-only: probe lines, the CP memory map
# the bootloader left in the carve-out, mailbox IRQ, no faults; regressions (multi-user, droid PulseAudio, audio HAL,
# TFA calibration unchanged; value never printed). No modem_v1 yet, so no CP boot and no device nodes expected.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1; printf 'RC=%s\n' "$?"; }
wait_up() { while read -r up rest < /proc/uptime; do [ "${up%%.*}" -ge "$1" ] && break; sleep 1; done; }
UENV="XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus"
capture uname -r
capture sh -c 'zcat /proc/config.gz 2>/dev/null | grep -E "MCU_IPC|SHM_IPC|COMPAT_32BIT_TIME"'
wait_up 150
capture cat /proc/uptime
printf '\nM112M1_PROBE\n'
capture sh -c "dmesg | grep -a -i -E 'mcu_ipc|shm_ipc|shmem|cp_mem|CP memory map|cp_boot_offset|table_id_ver|bin_count|dram_size|IPC:|VSS|CP shared memory|paddr=|zmb_off|acpm_base|modem|11920000' | grep -v -i -E 'mali' | head -n 60"
capture sh -c 'ls /sys/bus/platform/drivers/mcu_ipc /sys/bus/platform/drivers/shm_ipc 2>&1'
capture sh -c 'grep -i -E "mcu_ipc|11920000" /proc/interrupts'
capture sh -c 'grep -i -E "ed000000|modem" /proc/iomem; grep -E "^ *[0-9a-f]+-[0-9a-f]+ : reserved" /proc/iomem | head -n 0'
printf '\nM112M1_REGRESSION\n'
capture systemctl show -p SystemState -p NFailedUnits
capture sh -c "timeout 15 runuser -u phablet -- env $UENV pactl list short sinks | grep -E 'primary|fast'"
capture lxc-attach -n android -- /system/bin/getprop init.svc.vendor.audio-hal
v=$(amixer -c 0 cget "name=TFA Calibration" 2>/dev/null | sed -n 's/^ *: values=//p')
[ -n "$v" ] && [ -s /run/m112m1-expect ] && [ "$v" = "$(cat /run/m112m1-expect)" ] && echo "M112M1_CALIBRATION matches the stock record (value not printed)" || echo "M112M1_CALIBRATION DIFFERS or unreadable"
capture sh -c 'grep -E "^N:" /proc/bus/input/devices | head -n 12; nmcli -t -f DEVICE,STATE dev | head -n 4; ls /sys/class/bluetooth'
capture sh -c "dmesg | grep -c -E 'Unable to handle|SError|Internal error|BUG:|WARNING:'"
capture sh -c "dmesg | grep -a -E 'Unable to handle|SError|Internal error|BUG:|WARNING:' | head -n 20"
rm -f /run/m112m1-expect
printf '\nM112M1_DONE\n'
