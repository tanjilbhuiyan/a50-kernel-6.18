#!/bin/sh
# M12.3 A: CMU_PERI in the validated automatic mode (ADR-0014) — boot checks.
#  * clk_summary: cmu_peri registered, dout_cmu_peri_bus rate (expect 66625000), the I2C gate states/rates.
#  * The five I2C buses probe and their consumers (touch, keys, PMIC, codec) are present; touch IRQs counted.
#  * No lockup/fault signatures; soak to 780 s; closing state.
# Read-only. Started detached by run_m123a.sh; output /run/m123a-live.txt.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
mask() { sed -E 's/[0-9]{10,}/<digits>/g'; }
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1 | mask; printf 'RC=%s\n' "$?"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP' || true; }

printf 'M123A_START uptime=%s\n' "$(up)"
wait_up 120
capture cat /proc/uptime
printf '\nM123A_CLK\n'
capture sh -c 'test -r /sys/kernel/debug/clk/clk_summary && wc -l /sys/kernel/debug/clk/clk_summary || echo no_clk_debugfs'
capture sh -c 'grep -E "dout_cmu_peri_(bus|ip)|gout_peri_i2c_[0-6]_pclk|mout_pll_peri_bus_user" /sys/kernel/debug/clk/clk_summary | head -n 20'
printf '\nM123A_I2C\n'
capture sh -c 'ls -d /sys/bus/i2c/devices/i2c-* | wc -l; for a in /sys/class/i2c-adapter/i2c-*; do printf "%s " "${a##*/}"; cat "$a/name" 2>/dev/null; done'
capture sh -c 'for d in /sys/bus/i2c/devices/*; do n=$(cat "$d/name" 2>/dev/null); [ -n "$n" ] && printf "%s %s\n" "${d##*/}" "$n"; done | sort'
printf '\nM123A_CONSUMERS\n'
capture sh -c 'grep -E "mip4_ts|s2m|rt5665|tfa9872|s2mpb03" /proc/interrupts | head -n 10'
capture sh -c 'dmesg | grep -a -E "exynos9610-cmu|clk: |samsung-clk|i2c" | head -n 20'
printf '\nM123A_STATE_120\n'
capture systemctl show -p SystemState -p NFailedUnits
capture sh -c "dmesg | grep -a -c 'PAGE FAULT'; dmesg | grep -a -c -E 'soft lockup|Kernel panic'"
v=$(amixer -c 0 cget "name=TFA Calibration" 2>/dev/null | sed -n 's/^ *: values=//p')
[ -n "$v" ] && [ -s /run/m123a-expect ] && [ "$v" = "$(cat /run/m123a-expect)" ] && echo "M123A_CALIBRATION matches the stock record (value not printed)" || echo "M123A_CALIBRATION DIFFERS or unreadable"
printf '\nM123A_SOAK\n'
prev=""; i=0
while [ "$(up)" -lt 780 ]; do
    cur="$(systemctl show -p SystemState --value) $(systemctl show -p NFailedUnits --value) $(grep -a -c 'mip4_ts' /proc/interrupts) $(grep -oE 'gout_peri_i2c_[0-6]_pclk +[0-9]+' /sys/kernel/debug/clk/clk_summary 2>/dev/null | tr -s ' ' | tr '\n' ',')"
    if [ "$cur" != "$prev" ]; then printf 'T=%s %s\n' "$(up)" "$cur"; prev="$cur"; fi
    i=$((i + 1)); if [ $((i % 12)) -eq 0 ]; then printf 'T=%s heartbeat state=%s failed=%s faults=%s\n' "$(up)" \
        "$(systemctl show -p SystemState --value)" "$(systemctl show -p NFailedUnits --value)" "$(faults)"; fi
    sleep 15
done
printf '\nM123A_STATE_END\n'
capture sh -c 'grep -E "gout_peri_i2c_[0-6]_pclk" /sys/kernel/debug/clk/clk_summary | head -n 10'
capture systemctl show -p SystemState -p NFailedUnits
capture sh -c "grep -E 'mip4_ts' /proc/interrupts | head -n 3"
capture sh -c "dmesg | grep -a -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP' | head -n 10"
echo "M123A_FAULTS=$(faults)"
rm -f /run/m123a-expect
printf '\nM123A_DONE uptime=%s\n' "$(up)"
