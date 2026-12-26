#!/bin/sh
# M17.1: is the video codec block set up? No direct register reads inside the block (0x12cxxxxx): each unit has its own
# clock gate, a read with it off freezes the phone (2026-12-27, three times). Only the kernel's own reports. About 1 s.
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
echo "boot $(cut -c1-8 /proc/sys/kernel/random/boot_id) uptime $(cut -d. -f1 /proc/uptime)"
gate=$(busybox devmem 0x12102070 32); echo "TOP_GATE_MFC $gate"	# CMU_TOP, always reachable
dmesg | grep -a -E '12c[79]0000.iommu' | cut -c1-90
echo "SYSMMU drivers: $(ls /sys/bus/platform/drivers/exynos-sysmmu | grep -cE '12c[79]0000')"
# clk_summary reads the gate registers of CMU_MFC, which need the TOP gate (rvz froze here).
[ $(( gate >> 21 & 1 )) = 1 ] || { echo "STOP: block clock off, clk_summary not read"; exit 1; }
echo "CLK name enable_count rate"; grep -E "mfc" /sys/kernel/debug/clk/clk_summary | awk '{print $1,$2,$5}'
echo "FAULTS $(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Oops|blocked for more')"
