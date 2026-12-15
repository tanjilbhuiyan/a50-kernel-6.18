# M16.1 — Stock (4.14.194 UT) sensor hub and GNSS contract, read-only, 2026-12-15

Owner's phone on stock UT (Halium, Android 11 vendor), 192.168.180.130. Read-only; no files changed on the phone.

## Sensor hub (CHUB / nanohub) — parity row G9

### Kernel/DT surface (stock)
- DT node `contexthub` (`compatible = "samsung,exynos-nanohub"`):
  - interrupts: SPI 39 = `INTREQ_MAILBOX_SHUB2AP`, SPI 111 = `INTREQ_WDT_SHUB`
  - reg: `mailbox` 0x11980000 (0x200), `sram` 0x11200000 (0x40000), `dumpgpr` 0x111f0000 (0x100),
    `chub_reset` 0x11863d20 (0x10), `chub_baaw` 0x11100000 (0x100), `cmu_chub_qch` 0x11003010 (0x10)
  - `baaw,baaw-p-apm-chub = <0x40300 0x40800 0x11900>`
  - `reset-mode = "block"`, `os-type = "sensorhub/shub_exynos9610_a50.fw"`, `sensor-ldo-en`, `chub-irq-pin`,
    `ssp-acc-position`, `ssp-light-position`, `ssp-prox-thresh-addval`, `ssp-mag-*`, `clock-names`/`clocks`
- Vendor drivers (4.14 tree):
  - `drivers/staging/nanohub/` — 9 .c files, ~9.3 k lines (`chub.c`, `chub_ipc.c`, `comms.c`, `bl.c`, ...)
    firmware names: `SSP_BOOTLOADER_FILE = "sensorhub/shub_bl.fw"` (fallback `bl.unchecked.bin`) then
    `ipc->os_name` = `os-type` (`sensorhub/shub_exynos9610_a50.fw`)
  - `drivers/sensorhub/` — 17 .c files, ~15.4 k lines (`sensors_core.c` creates `/sys/class/sensors` and
    `/sys/class/sensor_event`, `ssp_dev.c`, `ssp_data.c`, `ssp_fcomm`/`ssp_comm`, `ssp_firmware.c`, grip `a96t3x6.c`)
  - config: `CONFIG_NANOHUB=y`, `CONFIG_NANOHUB_MAILBOX=y`, `CONFIG_SHUB_PMUCAL=y`; `NANOHUB_SPI`/`I2C` off

### The kernel surface the stock sensors HAL expects (`sensors.sensorhub.so`, Innov sensorhub)
Strings from the HAL:
- device nodes: `/dev/ssp_sensorhub` (primary), fallbacks `/dev/shub_sensorhub`, `/dev/batch_io`,
  `/dev/ssp_data_injection`, `/dev/shub_data_injection`, `/dev/iio:device%d`
- sysfs: `/sys/class/sensors/ssp_sensor/{enable,scontext_list,sensor_spec,shub_file}`, per-sensor
  `/sys/class/sensors/<name>/{name,raw_data,enable,power,vendor,calibration,...}`
- data dir `/data/vendor/sensorhub/`

### Stock state (read-only)
- `/sys/class/sensors`: `accelerometer_sensor, grip_sensor, gyro_sensor, light_sensor, magnetic_sensor,
  proximity_sensor, sensor_dev, ssp_sensor`; `/sys/class/sensor_event` exists
- sensors in `sensor_spec`: **ICM42605M** (accel + gyro), **AK09918C** (magnetometer), **TCS3701** (light/proximity),
  **STK3031** (grip)
- live data: accel `raw_data = 52,-233,4018`; light `raw_data = 0,0,0,0,0,0`; proximity `raw_data = 310`
- MCU: `mcu_name = CHUB_EXYNOS9610`, `mcu_rev = SLSI0121030800`, `reset_info = Kernel No Event` -> the hub is running
  its resident firmware
- consumers on stock UT: `sensorfwd.service` (running), `/vendor/bin/hw/android.hardware.sensors@2.0-service.multihal`,
  HAL lib `/vendor/lib64/hw/sensors.sensorhub.so`
- **firmware caveat:** `sensorhub/shub_exynos9610_a50.fw` / `shub_bl.fw` are **not present** on the UT image
  (`/vendor/firmware` = 30 files, none shub; no `.fw` anywhere; `/lib/firmware` absent;
  `firmware_class.path=/vendor/firmware`). The hub reports its own firmware running, so the port may not need a download
  at boot (verify in M16.2); a firmware update path would need the file from the stock firmware image.

## GNSS — parity row G10

### Kernel/DT surface (stock)
- DT node `gnss_pdata` (`compatible = "samsung,gnss_shdmem_if"`):
  - `shmem,name = "KEPLER"`, `shmem,ipc_size`, `shmem,ipc_offset`, `shmem,device_node_name`
  - mailbox interrupts: `mbx,int_ap2gnss_bcmd`, `mbx,int_ap2gnss_ipc_msg`, `mbx,int_ap2gnss_ack_wake_set/clear`,
    `mbx,irq_gnss2ap_bcmd`, `mbx,irq_gnss2ap_ipc_msg`, `mbx,irq_gnss2ap_rsp_fault_info`, `mbx,reg_bcmd_ctrl`
  - `reg_tx_head/tail`, `reg_rx_head/tail`, `reg_tx_ipc_msg`, `reg_rx_ipc_msg`, `fault_info`
- Vendor driver `drivers/misc/gnss_if/` — 7 .c files, ~5.3 k lines (`gnss_main.c`, `gnss_io_device.c`,
  `gnss_link_device_shmem.c`, `gnss_link_device_memory.c`, `gnss_keplerctl_device.c`, ...) -> misc device
  **`/dev/gnss_ipc`** (10,77) plus `/dev/umts_boot0` (CP/modem link), `/sys/power/wake_lock`/`wake_unlock`
- config: `CONFIG_GNSS_IF`? (vendor defconfig)

### Stock state (read-only)
- `/dev/gnss_ipc` present (crw-rw---- system system 10,77)
- consumers: `/vendor/bin/hw/vendor.samsung.hardware.gnss@2.0-service`,
  `/vendor/bin/hw/gpsd -c /vendor/etc/gnss/gps.cfg` (gnss_data_dir `/data/vendor/gps`),
  `lomiri-location-service.service` (running, UT side)
- HAL libs: `android.hardware.gnss@2.1-impl.so`, `vendor.samsung.hardware.gnss@2.0-impl.so`
- `dmesg` has no gnss messages in the current ring; no sysfs/debugfs gnss node

### 6.18 tree today
- no `drivers/staging/nanohub`, no `drivers/sensorhub`, no `drivers/misc/gnss_if`
- mainline has `drivers/gnss/{core.c,mtk.c}` (generic GNSS char device `/dev/gnssN`, serial/MTK oriented)

## Port boundary and boot order (proposal for M16.2 / M16.3)
1. **M16.2 sensor hub:** keep the vendor split, porting `drivers/staging/nanohub` (mailbox + SRAM + reset + IPC) and
   the `drivers/sensorhub` pieces that create `/sys/class/sensors` and `/dev/ssp_sensorhub`, under the same DT node
   (mailbox regs at 0x11980000, IRQs 39/111, reset via `chub_reset` 0x11863d20 / BAAW 0x11100000 / `cmu_chub_qch`).
   Verify with the stock `sensors.sensorhub.so` HAL (rotation, proximity, light). Long-term route: remoteproc/rpmsg + IIO.
2. **M16.3 GNSS:** port `drivers/misc/gnss_if` (shmem + mailbox, `/dev/gnss_ipc`) or a thin wrapper exposing
   `/dev/gnss_ipc` for the stock GNSS HAL; depends on the modem (`umts_boot0`) which already works (M11).
   Then measure an outdoor fix on stock and on 6.18 at the same place (UD3).

## Not yet measured
- Stock GNSS outdoor fix (TTFF, satellites) — needs to be outdoors.
- Exact list of per-sensor sysfs files the HAL reads in its init path (the strings above; verify in M16.2 boot).
- Whether the hub needs the firmware download when the kernel owns reset (M16.2 first boot).
