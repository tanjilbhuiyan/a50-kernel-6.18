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
- Hypothesis, **rejected by the rve log below**: `dwc3_core_init()` runs `phy_init` and the core soft reset before `phy_power_on` releases the PMU
  isolation (0x704). That depends on the state the bootloader leaves.
- Entry into Download mode: the owner put the phone there before all failed boots; the runner's reboot preceded both good
  ones. Few boots, may be coincidence.

## rve

`tools/review/build_rve.py rve`: rvd plus `tools/review/usb_udc_check.sh` before usb-moded. If no controller exists it saves
the kernel log to `/userdata/a50-usb/BOOT_ID/`, syncs, then binds dwc3 again. Host test: 5 cases passed. Against rvd only
cpio entry `init` and the initramfs path in the config differ; DT identical. BOOT `d24126fbced48746…`.

- 01:26:20 flashed (exit 0), Download mode entered by the owner. No USB device and no SSH in 260 s.
- 01:41:49 Download mode by the 900 s timer. 01:42:06 stock flashed (exit 0).
- Laptop kernel log: no USB event at all between 01:26:20 and 01:41:47, so rve never enumerated.
- Stock post-flight **failed**: no login over USB. Stock did enumerate at 01:42:33 as `04b9:0afe`, bcdDevice 4.14, one
  mass-storage interface and no RNDIS (an earlier version said "no USB device": the check only searched `04e8|1209`). Live hashes, fsck, calibration and the saved
  log are all unread. Raw: `src/m12/rve-raw`, `src/m13/chain-stock-20261226-014149` (local).

## Result of rve: the PMIC driver failed (read 14:58, after the PC-mode command on stock)

Stock verified first: live DTB, DTBO and BOOT match, userdata clean (8,016 files), calibration matches.

- `vdd_ldo37: Bringing 3300000uV into 2800000-2800000uV`, `failed to apply … -22`, `s2mpu09-acpm … probe … failed with
  error -22` at 0.927 s.
- devices_deferred: `usb@13200000` waits for LDO14, `mmc@13550000` for LDO2, `5-001b` (rt5665) for LDO40.
- The dwc3 re-bind returned ENODEV: the glue driver never probed, so there was no dwc3 device to bind.
- The driver writes only LDO2 and LDO35 (m15j lesson), so the regulator core got -EINVAL for LDO37.
- `src/m13/chain-stock-20261207-143141/dump.txt` has the same LDO37 error on 2026-12-07.
- On stock LDO37 is 2.8 V, disabled, no users. Why the start value varies is **not proven**. Guess: a power-off resets the
  PMIC, a warm restart from stock keeps its values.

## rvf (kernel `69ccabcdc`: warn and skip the rail)

DT and cpio identical to rve. BOOT `f114502b3327996a…`. Download mode entered by the owner.

- 15:02:02 flashed. LDO37 3.3 V (DT 2.8), LDO38 3.0 V (DT 3.3), LDO40 2.8 V (DT 3.3): all skipped.
- `udc=13200000.usb present`, state configured, USB SSH by 15:02:56 (uptime 39 s). microSD SDR104 detected. 0 kernel faults.
- rt5665 deferred on LDO40 (MICVDD): no sound card on such boots.
- 15:03:50 stock flashed (exit 0). Verified 15:45 after a replug and the PC-mode command: live images,
  fsck clean (8,019 files), calibration. Stock rails: LDO40 3.3 V enabled, LDO37 2.8 V and LDO38 3.3 V disabled.

## rvg (kernel `a61568c2d`)

LDO40 added to the writable rails. Register 0x61, 1.8 V + 25 mV steps, as in the 4.14 driver; 3.3 V as in the stock DT.
BOOT `25cb3956d919ece9…`, DT and cpio identical to rvf.

- 15:46:44 flashed (Download mode entered by the owner). USB SSH by uptime 37 s.
- 10 samples, uptime 37–309 s: UDC configured, one sound card, 0 kernel faults. PulseAudio lists sink.primary-out.
  devices_deferred empty, microSD present. USB enumerated again after a cable replug.
- LDO37 2.8 V, LDO38 3.3 V, LDO40 3.3 V from the start: **the rail fault did not occur**, the LDO40 write is not proven.
  Owner-entered Download mode is therefore not sufficient to trigger it. Boot arguments (reset_reason, pwrsrc) equal rvf.
- Readable 6.18 logs: fault in 3 (2026-12-07, rve, rvf), not in 27.
- Playback was not checked by ear.
- 15:52:53 stock flashed; CHAIN_STOCK_OK 15:57.

## USB-C without VBUS after some plug-ins (rvj, rvl; 3 cases on 2026-12-26)

- Cases: 18:08 (rvj/rvi session), after the 19:14 restart, and 19:45 (rvl, cold start, cable plugged in later). Host sees nothing,
  the phone logs "no VBUS" until a replug. The third case ended with the replug at 19:53:02.
- The CC chip (SM5713, i2c_0 @0x33) has no driver on 6.18. Read-only dump with the cable working
  (`tools/m12/cc_log.py`): CC_STATUS 0x11 (partner is source, phone is sink, flip 0), **CC_CNTL1 0x80 = dual role**
  (4.14: 0x84 = sink only, 0x80 = "Release SNK Only"), CC_CNTL2 0x12 (4.14 default).
- **Hypothesis:** phone and laptop are both dual-role, so the roles are settled by chance at each plug-in. When the phone
  becomes the source, 4.14 switches on 5 V, 6.18 does nothing, so neither side supplies VBUS.
  **Prediction:** a failed plug-in shows CC_STATUS bits 2:0 = 2 (phone=SOURCE). **Falsifier:** 0 or 1 while VBUS is missing,
  or failures that follow the plug orientation (flip).
- Test: recorder on the phone from 19:54:16 (40 min, /run/cc_log.txt), owner replugs 6 times the same way up.

### Result (19:56-19:59): the hypothesis is confirmed

- 7 plug-ins seen by the chip, all flip=0: 6 worked (CC_STATUS 0x11, phone=sink), **1 failed: 19:57:20-19:57:41 CC_STATUS
  0x02 = phone is the source**, STATUS1 0x6e (VBUSPOK clear, VBUSUVLO set), nothing on the host. The prediction is met; plug
  orientation is not the cause. `reference/m12-usb-c/rvl-replug-7x.txt`.
- Candidate fix: CC_CNTL1 = 0x84. 4.14 calls it "SNK_Only" and sets it for charging while switched off (`lpcharge`).
  Cost: no USB host/OTG through the phone's port; 6.18 has no VBUS supply for that today, so nothing is lost now. Full
  dual-role parity needs a typec driver with OTG boost.
- Trial armed 19:59:45 (`tools/m12/cc_sinkonly_trial.py`, one register, not permanent): one unplug compares the CC
  state machine before and after the write. **Prediction:** the state alternates at 0x80 and stands still at 0x84.

### Sink-only trial on rvl (20:00-20:03)

- First unplug, 4 s at CC_CNTL1 0x80: the state machine alternates between 2 and 9 (109 changes): the chip offers itself as sink and
  source in turn. The cable came back during the write, so there is no unplugged sample at 0x84 yet; trial 2 is armed.
- At 0x84: 5 of 5 plug-ins attached as sink with USB up, one of them with the plug turned over (CC_STATUS 0x31).
  With 1 failure in 7 before, 5 successes alone prove little; the state-machine sample decides.
- The owner saw "not charging yet" after a replug although USB was up: `sm5713_battery` has no interrupt and looks for VBUS every
  30 s (`SM5713_CHG_KICK_MS`), so charging and the icon may start up to 30 s late. Next step: use the CC interrupt (gpa2-3 in the stock DT).
- Fix: `drivers/usb/typec/sm5713.c` (66 lines), node `typec@33` on i2c_0, `CONFIG_TYPEC(_SM5713)=y`, kernel `2c9bdcc5b`, image **rvm**.
  `reference/m12-usb-c/rvl-sinkonly-trial-1.txt`.
- **Trial 2 (20:04:22), decisive:** unplugged at 0x84, the state machine stays at 2 in all 1443 samples over 8 s (at 0x80: 2 and 9
  alternating, 109 changes in 4 s). The chip no longer offers itself as a source. Prediction met; the 6th sink-only
  plug-in worked too. `reference/m12-usb-c/rvl-sinkonly-trial-2.txt`.
- Image **rvm**: kernel `2c9bdcc5b`, BOOT `88c61de4aa3f3780…`, DT `39d70ddc7fc71a91…`. Built and pinned, **not flashed**. **Prediction:** "sm5713-typec …
  sink only" at start, CC_CNTL1 0x84 without the trial script, also after a power-off. **Falsifier:** 0x80, or a plug-in
  with CC_STATUS 0x02.

### rvm on the phone (20:07:22, owner's go, stayed on 6.18)

- `sm5713-typec 1-0033: sink only, CC status 0x31` at 0.18 s; CC_CNTL1 0x84 read back. The CC chip may have kept 0x84 from
  the trial over the warm flash, so the **power-off test decides**. Sound card, rails, 21 buffers, Wi-Fi, modem up, 0 faults.
- Seen on this start: rt5665, the SD clock and Mali devfreq start at 10.28 s instead of about 1 s, nothing in between: they
  look deferred until the 10 s deferred-probe timeout. One of 10 saved logs with this line shows the same (m16k, 9.80 s), so
  it is older than this driver. Cause open; check the next starts.
- `reference/m12-usb-c/rvm-first-boot.txt`.

### rvm after a power-off: passed

- 20:16:10 cable out, power off, start with the button; a real PMIC reset (LDO40 "Bringing 2800000uV"). Boot `e0242fee`:
  driver at 0.15 s with CC status 0x00 (no cable), CC_CNTL1 0x84. Cable plugged in at about 64 s of uptime: attached as sink, USB up
  at 20:19:31 with no second plug-in on the host. Sound, Wi-Fi, modem, sensors up, 0 faults. The same sequence failed on rvl.
- Sink-only so far: 7 of 7 plug-ins, and the state machine no longer alternates. Prediction met.
- The rt5665 probe was early (0.61 s) this time, but "Could not lock PLL fout_mmc_pll" came at 9.97 s again.
- `reference/m12-usb-c/rvm-poweroff.txt`, `rvm-after-poweroff.txt`.

## Charging noticed up to 30 s late: plug interrupt, image rvs

- The charger block has its own line, gpa2-2 (stock `sm5713,irq-gpio`, level low), so the USB-C chip's gpa2-3 is not needed. INT1 bit 0 VBUSPOK, bit 1 VBUSUVLO.
- The line is shared with the MUIC and the fuel gauge: all other sources are masked. On an event the charger work runs after 100 ms and reports
  the supplies as changed, and again after 1 s (port type and CHG_ON follow later). The 30 s watchdog kick stays; without the interrupt the old polling remains.
- **Prediction:** `battery/status` changes within 2 s of a plug or unplug; the sm5713 interrupt count grows by a few per plug. **Falsifier:** the count
  runs up by itself (a source is still pending) or stays 0.
- Image **rvs**: kernel `bbcee2a2f`, BOOT `797dc622c53ad6af…`, DT `40844a315151cf49…`, config and cpio as rvr. Built and pinned, **not flashed**.

## Result of rvs (21:14:30, owner's go, stayed on 6.18): the interrupt ran up by itself

- Boot `b7e98ca4`: 0 faults, sound, Wi-Fi, buffers and USB as on rvr. **Falsifier met:** the sm5713 interrupt fired 700-1200 times a second from the start with no plug event (about 10 % of one core).
- Registers read by hand while it ran: INT_SOURCE 0, charger INT1-6 0, MUIC INT 0, masks as written (0xfc, 0xff ...; MUIC 0xff 0xff; FG 0x1f), FG INT 0.
  **After these reads the rate was 0.** The handler and the setup never read FG INT (0x71 reg 0x02) and INT_SOURCE (0x49 reg 0x00); one of the two must
  hold the line. Likely FG INT: the setup masks it but does not clear what was pending. Stock reads both.
- Next: a replug on this image. If the interrupts run up again after it, INT_SOURCE is the one to read in the handler; if they stay low, FG INT alone.
- **Replug on rvs (owner):** unplug seen at 158.70 s, reported to user space at 158.75 s; plug at 217.22 s, reported at 217.30 s, charging at
  217.42 s. **One interrupt per event** (50862 -> 50863 -> 50864) and quiet afterwards. The prediction (within 2 s) is met.
- INT_SOURCE was not read by the handler and no storm followed, so FG INT was the held source. Fix: the handler reads FG INT too, as stock does. Image **rvt**.
- The logger stopped at the plug-in (uevent buffer full, a fault of `plug_log.py`, fixed), so the second report 1 s later was only seen for the unplug.
- `reference/m12-usb-c/rvs-replug.txt`.
- Image **rvt**: kernel `0bde09885`, BOOT `ec5f5ec950b2756e…`, DT, config and cpio as rvs. Built and pinned, **not flashed**. **Prediction:** the interrupt count stays
  at a few after the start and grows by one per plug event. **Falsifier:** hundreds a second.

## Result of rvt (21:23:43, owner's go, stayed on 6.18): interrupt quiet, fix not yet exercised

- Boot `ea8a48f2`: 0 faults, sound, Wi-Fi, modem, buffers, USB as before. Interrupt count **0** at 47 s of uptime (rvs: 21000 at 21 s).
- This does not prove the fix: the FG event was cleared by hand on rvs and the chip keeps its state over the forced restart, so there was nothing to
  clear. Proof needs a start where the event is pending (first rvs start was the first with this driver after rvr; a start after a power-off may do it).
- `reference/m12-usb-c/rvt-first-boot.txt`, `rvt-irq.txt`. Replug pending.

## rvt after a menu power-off, started without the cable (boot `d544187a`)

- "no VBUS" at 1.5 s and 31.7 s, cable in after that: **1 interrupt in all, charging, USB up**. Sound card, microSD and Wi-Fi came up; 0 faults.
- The fuel-gauge event was not pending after the power-off either (it would have made a second interrupt), so the clearing itself is still not
  exercised. Two starts without a runaway. If the count ever runs up again, this fix is wrong.
- The logger's file of the replug before the power-off was lost (tmpfs). The unplug side was measured on rvs only; the code path is the same.
- `reference/m12-usb-c/rvt-poweroff-start.txt`. The 74 "warnings" counted there are a search error ("DEBUG:" matches "BUG:").
