#!/bin/sh
# M16.2 sensor hub bring-up check: does the CHUB/nanohub + sensorhub driver probe and expose the HAL surface.
export LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m16; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m16_sensors.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops|SysMMU.*fault' || true; }
log "M16_START uptime=$(up) kernel=$(uname -r)"
wait_up 110
log "M16_DMESG"
dmesg | grep -a -iE "nanohub|contexthub|chub|sensorhub|ssp_|sensors_core|sensors:|tc3xxk|grip" | head -60 | sed 's/^/    /' | tee -a "$OUT"
log "M16_DEV $(ls /dev/ssp_sensorhub /dev/shub_sensorhub /dev/context_hub /dev/batch_io /dev/ssp_data_injection 2>&1 | tr '\n' ' ')"
log "M16_SYSFS_SENSORS $(ls /sys/class/sensors 2>/dev/null | tr '\n' ' ')"
log "M16_SYSFS_EVENT $(ls /sys/class/sensor_event 2>/dev/null | tr '\n' ' ')"
log "M16_SSP_SENSOR $(ls /sys/class/sensors/ssp_sensor 2>/dev/null | tr '\n' ' ')"
for s in accelerometer_sensor gyro_sensor light_sensor proximity_sensor magnetic_sensor grip_sensor; do
    if [ -e "/sys/class/sensors/$s/raw_data" ]; then
        log "M16_RAW $s=$(cat /sys/class/sensors/$s/raw_data 2>&1 | head -1)"
    fi
done
for f in mcu_name mcu_rev reset_info; do
    [ -e "/sys/class/sensors/ssp_sensor/$f" ] && log "M16_MCU $f=$(cat /sys/class/sensors/ssp_sensor/$f 2>/dev/null)"
done
wait_up 160
for s in accelerometer_sensor light_sensor proximity_sensor; do
    if [ -e "/sys/class/sensors/$s/raw_data" ]; then
        log "M16_RAW2 $s=$(cat /sys/class/sensors/$s/raw_data 2>&1 | head -1)"
    fi
done
log "M16_IRQ_A $(grep 11920000.mailbox /proc/interrupts | tr -s ' ')"; sleep 10; log "M16_IRQ_B $(grep 11920000.mailbox /proc/interrupts | tr -s ' ')"
log "M16_IRQ $(grep -i -E 'chub|shub|mailbox' /proc/interrupts | tr -s ' ' | tr '\n' ';')"
log "M16_GPIO_LDO $(grep -A1 -i 'gpm21:' /sys/kernel/debug/gpio 2>&1 | tr -s ' ' | tr '\n' ';')"
log "M16_HAL $(pgrep -fa 'sensors@2.0-service.multihal' | head -1)"
log "M16_SCONTEXT $(od -An -tx1 /sys/class/sensors/ssp_sensor/scontext_list 2>&1 | head -2 | tr -s ' ' | tr '\n' ' ')"
log "M16_SPEC $(head -c 300 /sys/class/sensors/ssp_sensor/sensor_spec 2>/dev/null | od -An -c | head -3 | tr -s ' ' | tr '\n' ' ')"
log "M16_IIO $(cat /sys/bus/iio/devices/*/name 2>/dev/null | tr '\n' ' ')"
log "M16_ENABLE $(cat /sys/class/sensors/ssp_sensor/enable 2>&1)"
log "M16_SENSORFWD $(journalctl -b -u sensorfwd --no-pager -o cat 2>/dev/null | tail -15 | tr '\n' '|')"
log "M16_HALLOG $(timeout 15 lxc-attach -n android -- /system/bin/logcat -d -b all 2>/dev/null | grep -a -i -E 'sensor|ssp|multihal' | tail -25 | tr '\n' '|')"
# Control: enable the accelerometer (legacy type 1) at the kernel level, read, then restore the previous state.
if [ "$(cat /sys/class/sensors/ssp_sensor/enable 2>/dev/null)" = "0" ]; then
    echo 11 > /sys/class/sensors/ssp_sensor/enable 2>/dev/null; log "M16_CTRL_EN rc=$? enable=$(cat /sys/class/sensors/ssp_sensor/enable)"
    sleep 2; log "M16_CTRL_RAW1 $(cat /sys/class/sensors/accelerometer_sensor/raw_data 2>&1)"
    sleep 1; log "M16_CTRL_RAW2 $(cat /sys/class/sensors/accelerometer_sensor/raw_data 2>&1)"
    echo 10 > /sys/class/sensors/ssp_sensor/enable 2>/dev/null; log "M16_CTRL_DIS enable=$(cat /sys/class/sensors/ssp_sensor/enable)"
fi
log "M16_USI $(dmesg | grep -a usi_v2 | tr -s ' ' | tr '\n' '|')"
log "M16_SPECFULL $(tr -c '[:print:]' ' ' < /sys/class/sensors/ssp_sensor/sensor_spec 2>/dev/null | tr -s ' ' | head -c 600)"
log "M16_DMESG_TAIL"
dmesg | grep -a -iE "nanohub|contexthub|chub|sensorhub|ssp_|sensors|firmware" | tail -40 | sed 's/^/    /' | tee -a "$OUT"
log "faults=$(faults)"
# CHUB firmware's own log (SRAM ring -> flush_log -> debugfs), as read on stock: reference/m16/stock-chub-fw-log.txt
mountpoint -q /sys/kernel/debug || mount -t debugfs none /sys/kernel/debug
log "M16_GPM89 $(grep -E 'gpm(8|9)-0' /sys/kernel/debug/pinctrl/11c20000.pinctrl-samsung-pinctrl/pinmux-pins 2>&1 | tr -s ' ' | tr '\n' '|')"
log "M16_CLK $(grep -E ' (mout|dout)_clk_cmgp_(i2c|usi01) ' /sys/kernel/debug/clk/clk_summary 2>&1 | tr -s ' ' | tr '\n' '|')"
log "M16_AMP $(dmesg | grep -aiE 'tfa98|11d10000' | tail -4 | tr -s ' ' | tr '\n' '|')"
log "M16_GRIPDMESG $(dmesg | grep -aE 'tc3xxk|i2c-grip' | tail -8 | tr -s ' ' | tr '\n' '|')"
for f in name vendor grip_firm_version_panel grip_firm_version_phone grip_md_version_panel grip_raw grip_baseline grip_threshold grip_sar_enable; do
	log "M16_GRIP $f=$(timeout 3 cat /sys/class/sensors/grip_sensor/$f 2>&1)"
done
log "M16_SPECSHA size=$(wc -c < /sys/class/sensors/ssp_sensor/sensor_spec) sha256=$(sha256sum /sys/class/sensors/ssp_sensor/sensor_spec | cut -d' ' -f1)"
log "M16_HALLIST $(timeout 15 lxc-attach -n android -- /system/bin/logcat -d -b all 2>/dev/null | grep -a 'SensorsHub' | grep -aE 'SensorList|name ' | tr -s ' ' | cut -d' ' -f6- | tr '\n' '|')"
echo 1 > /sys/devices/platform/11980000.contexthub/flush_log 2>/dev/null; log "M16_HUBLOG_FLUSH rc=$?"
timeout 4 cat /sys/kernel/debug/nanohub/fw 2>&1 | tr -c '[:print:]\n' '.' | sed 's/^/M16_HUBLOG /' | tee -a "$OUT"
log "M16_HUBLOG_END"
# Review-fix regression lines (docs/13-code-review.md "Fix pass"; read-only). Values are counts or states, no MACs/SSIDs.
log "M16_RV_SAE iw=$(command -v iw >/dev/null && echo yes || echo no) phy_sae=$(iw phy 2>/dev/null | grep -a -c -i 'SAE') nm_sae=$(nmcli -t -f WIFI-PROPERTIES device show wlan0 2>/dev/null | grep -a -i -c sae) wifi_state=$(nmcli -t -f DEVICE,STATE dev 2>/dev/null | awk -F: '$1=="wlan0"{print $2}')"
log "M16_RV_CHG errs=$(dmesg | grep -a -c -E 'not confirmed|charge limits not programmed|charge FET enable failed|charging off') status=$(cat /sys/class/power_supply/battery/status 2>/dev/null) online=$(cat /sys/class/power_supply/*/online 2>/dev/null | paste -sd/)"
log "M16_RV_PMU warn=$(dmesg | grep -a -c -E 'cpupm|deep idle (disabled|off)|cpucl1-cmu') c2_usage=$(for c in 0 1 2 3 4 5 6 7; do cat /sys/devices/system/cpu/cpu$c/cpuidle/state1/usage 2>/dev/null || echo -; done | paste -sd/)"
log "M16_RV_IOMMU link_err=$(dmesg | grep -a -c -E 'device link|sysmmu.*link') acpm_err=$(dmesg | grep -a -i acpm | grep -a -c -i -E 'fail|error')"
log "M16_RV_MIP4 update_fw=$(ls /sys/bus/i2c/drivers/*mip4*/*/update_fw 2>/dev/null | wc -l) power_err=$(dmesg | grep -a -i mip4 | grep -a -c -i -E 'enable|power.*fail')"
log "M16_RV_EFS $(dmesg | grep -a 'a50-efs-addresses:' | sed 's/^\[[^]]*\] //' | tr '\n' '|')"
log "M16_RV_DECON err=$(dmesg | grep -a -i decon | grep -a -c -i -E 'begin_cpu_access|vmap|iomem|fail')"
log "M16_SENSORS_DONE uptime=$(up)"
# Chain-mode wrapper for rvc (= rvb image, retry after the rvb USB failure) (2026-12-25): after the sensor lines, hold the boot for the M16.2 owner session
# (tools/m16/owner_checks.sh root@10.15.19.82 ..., run from the host). The host creates /run/m16-owner-done when the
# session ends; the hold also stops at uptime 840 s, before the diag kernel's 900 s timed dump.
log "M16RVC_HOLD uptime=$(up) waiting for /run/m16-owner-done (max uptime 840)"
while [ ! -e /run/m16-owner-done ] && [ "$(up)" -lt 840 ]; do sleep 2; done
log "M16RVC_DONE uptime=$(up) owner_flag=$([ -e /run/m16-owner-done ] && echo yes || echo no)"
