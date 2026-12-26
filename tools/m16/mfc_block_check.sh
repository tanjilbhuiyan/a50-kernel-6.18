#!/bin/sh
# M17.1: power and clocks of the video codec block, read-only, one register at a time (a hang shows the last name). About 2 s.
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
r() { printf '%s ' "$1"; echo "a50: reading $1" > /dev/kmsg; busybox devmem "$2" 32; }
echo "boot $(cut -c1-8 /proc/sys/kernel/random/boot_id) uptime $(cut -d. -f1 /proc/uptime)"
st=$(busybox devmem 0x118640a4 32); echo "PMU_STATUS $st"
[ $(( st & 0xf )) = 15 ] || { echo "block is off, stop"; exit 1; }
clocks() { grep -E "mfc" /sys/kernel/debug/clk/clk_summary | awk '{print $1,$2,$5}' | head -44; echo "SYSMMU drivers: $(ls /sys/bus/platform/drivers/exynos-sysmmu | grep -cE '12c[79]0000')"; }
# All registers below 0x12cxxxxx need the TOP gate (bit 21). Reading them without it froze the phone on 2026-12-27, and on
# rvz and later the kernel turns it off when the block is idle: the clocks and drivers are all that is checked then.
gate=$(busybox devmem 0x12102070 32); echo "TOP_GATE_MFC $gate TOP_GATE_WFD $(busybox devmem 0x12102074 32)"
if [ -e /sys/firmware/devicetree/base/soc@0/clock-controller@12c00000 ] || [ $(( gate >> 21 & 1 )) = 0 ]; then
	echo "block clock is managed by the kernel or off: block registers not read"; clocks; exit 0
fi
r CMU_MUX_MFC_USER 0x12c00100
r CMU_MUX_WFD_USER 0x12c00120
r CMU_DIV_BUSP 0x12c01800
r CMU_GATE_MFC_ACLK 0x12c0203c
r CMU_GATE_SYSMMU0 0x12c02070
r CMU_GATE_SYSMMU1 0x12c02074
r CMU_QCH_MFC 0x12c0302c
r SYSMMU0_VERSION 0x12c70034
r SYSMMU1_VERSION 0x12c90034
r SYSMMU0_CTRL 0x12c70000
r MFC_VERSION 0x12c3f028
clocks
echo "FAULTS $(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Oops|blocked for more')"
