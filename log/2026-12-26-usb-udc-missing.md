# 6.18 USB failure: no USB device controller registered (2026-12-26)

Read-only journal analysis on stock, then one test boot (rve). Kernel `a50-review-fixes` @ `2041268b9`.

## Boots of 2026-12-25 (journal of the phone)

| Flash | Image | usb-moded | USB |
|---|---|---|---|
| 21:37 | rvb | started | worked |
| 22:24 | rvb | not on D-Bus | none |
| 22:34 | rvc (= rvb) | not on D-Bus | none |
| 22:40 | m16q | not on D-Bus | none |
| 23:52 | rvd | started | worked |

## Failed m16q boot

- `ubports-usb-moded-configurator` line 88 (`echo "$CONTROLLER" > g1/UDC`) failed five times in 2.2 s, which is the systemd
  start limit, so usb-moded never ran. It is `ExecStartPre`, so `USB_MODED_ARGS` has no effect on it.
- "I/O error" is not an errno: dash prints it for every failed write (checked with `/dev/full` on the phone).
- `/usr/bin/usb-tethering` pipes `ls /sys/class/udc` into `g1/UDC`. It printed no write error and no `usb0` existed.
  A listed controller would have given one or the other, so the list was **empty** (inference from these two facts).
- rvb/rvc 22:2x–22:3x: same missing D-Bus service, but their early journal is gone, so the same cause is not proven.

## Ruled out / open

- Wrong controller name from `sys.usb.controller`: rejected. Android init contains both the property name and
  `/sys/class/udc`, no vendor rc sets the property.
- Hypothesis, unproven: `dwc3_core_init()` runs `phy_init` and the core soft reset before `phy_power_on` releases the PMU
  isolation (0x704). That depends on the state the bootloader leaves.
- Entry into Download mode: the owner put the phone there before all failed boots; the runner's reboot preceded both good
  ones. Few boots, may be coincidence.

## rve

`tools/review/build_rve.py rve`: rvd plus `tools/review/usb_udc_check.sh` before usb-moded. If no controller exists it saves
the kernel log to `/userdata/a50-usb/BOOT_ID/`, syncs, then binds dwc3 again. Host test: 5 cases passed. Against rvd only
cpio entry `init` and the initramfs path in the config differ; DT identical. BOOT `d24126fbced48746…`.

- 01:26:20 flashed (exit 0), Download mode entered by the owner. No USB device and no SSH in 260 s.
- 01:41:49 Download mode by the 900 s timer. 01:42:06 stock flashed (exit 0).
- Stock post-flight **failed**: no login over USB. 02:42 still no USB device. Live hashes, fsck, calibration and the saved
  log are all unread. Raw: `src/m12/rve-raw`, `src/m13/chain-stock-20261226-014149` (local).
