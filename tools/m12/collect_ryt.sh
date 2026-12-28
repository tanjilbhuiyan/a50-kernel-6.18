#!/bin/sh
# ryt (M17.2), as rxa: rwz with the domains released by hand. Read-only.
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
echo "M12RYT_START uptime=$(cut -d. -f1 /proc/uptime) boot=$(cut -c1-8 /proc/sys/kernel/random/boot_id)"
for d in syscon-reboot syscon-poweroff; do echo "$d: $(ls /sys/bus/platform/drivers/$d 2>&1 | grep syscon | tr '\n' ' ')"; done
dmesg | grep -a -iE 'syscon-(reboot|poweroff)' | head -4
echo "BUFFERS on: $(cat /sys/bus/iio/devices/iio:device*/buffer/enable | grep -c 1)"
echo "AUTOBRIGHT $(dbus-send --system --print-reply --dest=com.lomiri.Repowerd /com/lomiri/Repowerd com.lomiri.Repowerd.getBrightnessParams | grep -o 'boolean.*')"
echo "UDC $(cat /sys/class/udc/*/state) WIFI $(nmcli -t -f DEVICE,STATE dev | grep ^wlan0) SOUND $(grep -c '^ *[0-9]' /proc/asound/cards) GNSS $(ls /dev/gnss_ipc)"
dmesg | grep -a -E 'regulator_3v3|regulator_1v8|rt5665 5-001b' | head -6
for r in /sys/class/regulator/regulator.*; do case "$(cat $r/name)" in regulator_3v3|regulator_1v8) echo "RAIL $(cat $r/name) $(cat $r/state) $(cat $r/microvolts) users=$(cat $r/num_users)";; esac; done
echo "TYPEC driver: $(ls /sys/bus/i2c/drivers/sm5713-typec 2>&1 | grep 0033) / $(dmesg | grep -a 'sm5713-typec' | tail -1 | cut -c1-90)"
echo "CHARGE battery=$(cat /sys/class/power_supply/battery/status) usb=$(cat /sys/class/power_supply/usb/online)"
echo "PLL msg=$(dmesg | grep -a -c 'Could not lock PLL') con0=$(busybox devmem 0x12100100 32) con3=$(busybox devmem 0x1210010c 32) rate=$(cat /sys/kernel/debug/clk/fout_mmc_pll/clk_rate)"
dmesg | grep -a -E 'mmc2: new|Bus speed .*actual 1|initrd: Finished loading|Run /init' | cut -c1-120
r0=$(dmesg | grep -a -c 'slot req [34]00000Hz')
echo 1 > /proc/sys/vm/drop_caches; a=$(date +%s%N); n=$(timeout 45 busybox dd if=/dev/mmcblk2 bs=1M count=1000 skip=3000 2>/dev/null | wc -c); b=$(date +%s%N)
echo "SD read $((n / 1048576)) of 1000 MB, $((n / ((b - a) / 1000))) MB/s, card resets $(( $(dmesg | grep -a -c 'slot req [34]00000Hz') - r0 ))"
echo "MODEM $(dbus-send --system --print-reply --dest=org.ofono /ril_1 org.ofono.NetworkRegistration.GetProperties 2>/dev/null | grep -A1 '"Status"' | tail -1 | grep -o '"[a-z]*"')"
echo "RTC $(cat /sys/class/rtc/rtc0/name) hctosys=$(cat /sys/class/rtc/rtc0/hctosys) $(cat /sys/class/rtc/rtc0/date) $(cat /sys/class/rtc/rtc0/time) minus system $(( $(cat /sys/class/rtc/rtc0/since_epoch) - $(date +%s) )) s, lost requests $(dmesg | grep -a -c 'A50ACPM timeout')"
dmesg | grep -a -iE 's5m-rtc|RTC not registered' | cut -c1-120
dmesg | grep -a -E 's2mpb03|vdd_ldo37|LDO37' | cut -c1-120
for r in /sys/class/regulator/regulator.*; do case "$(cat $r/name)" in *CAM*|vdd_ldo37) echo "RAIL $(cat $r/name) $(cat $r/state) $(cat $r/microvolts)";; esac; done
echo "CAM I2C (want 6): $(ls -d /sys/bus/platform/drivers/exynos5-hsi2c/*.i2c | grep -cE '/13(8[abcd]|92|93)0000')"
echo "CAM SYSMMU (want 3): $(ls /sys/bus/platform/drivers/exynos-sysmmu | grep -cE '^14(55|74|77)0000') PHY: $(ls /sys/bus/platform/drivers/exynos-mipi-video-phy | grep -c phy)"
dmesg | grep -a -E '1455|1474|1477|138[abcd]0000|139[23]0000|exynos9610-cmu|cmu-(cam|isp)' | cut -c1-120 | head -20
echo "CAMERA nodes (want 41): $(ls /dev/video1[0-9][0-9] /dev/video2[0-9][0-9] 2>/dev/null | wc -l) deferred: $(cat /sys/kernel/debug/devices_deferred | cut -f1 | tr "\n" " ")"
dmesg | grep -a -E "probe\(|_probe done|sensor_id|fimc_is_probe:|probe fail" | cut -c1-110 | tail -20
echo "FLASH $(ls /sys/class/camera/flash 2>&1 | grep rear_flash) torch=$(cat /sys/class/leds/torch/brightness)"; dmesg | grep -a -E "sm5713-torch|flash_sm5713" | cut -c1-110
echo "WAYDROID fuse=$(ls /dev/fuse) uhid=$(ls /dev/uhid) tun=$(ls /dev/net/tun) legacy-nat=$(iptables-legacy -t nat -L -n 2>&1 | grep -c ^Chain) overlay=$(grep -c overlay /proc/filesystems) swap=$(grep -c zram /proc/swaps)"
echo "SCALER $(ls -l /dev/video50 2>&1 | cut -d" " -f1,3,4) $(dmesg | grep -i "scaler version" | cut -c1-120)"
echo "DOMAINS $(grep -E "^[A-Z]" /sys/kernel/debug/pm_genpd/pm_genpd_summary | tr -s " " | tr "\n" ";")"
echo "MTP $(ls -l /dev/mtp_usb 2>&1 | cut -d" " -f1,3,4) functions: $(ls /sys/kernel/config/usb_gadget/*/functions | tr "\n" " ") linked: $(ls /sys/kernel/config/usb_gadget/*/configs/c.1 | tr "\n" " ")"
echo "DESKTOP android=$(timeout 5 lxc-info -n android -s -H) lightdm=$(systemctl is-active lightdm) shell=$(pgrep -c -f 'lomiri( |$)') binder: $(ls /dev | grep binder | tr "\n" " ") failed units: $(systemctl --failed --no-legend --plain | cut -d" " -f1 | tr "\n" " ")"
echo "FAULTS $(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Oops|blocked for more')"
echo "M12RYT_DONE"
