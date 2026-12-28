# 2026-12-28: loose ends: swap, networks joined on the wrong Wi-Fi device (`rys`, `ryt`)

## Swap

- The first fix (no `max_comp_streams` in the zram line) was installed and **did not work**: Android 11's `fs_mgr` opens that file whenever it has to set
  the size. The container has no `/dev/block/zram0` either.
- Now Ubuntu Touch's `a50-container-prepare.sh` sets up the swap itself. Installed in the phone's system image with the owner's go; the old file is
  `/userdata/a50-container-prepare.sh.before-swap-fix`. After a restart: 2.8 GB zram swap, container and desktop normal, 0 faults.
- Published in our a50-ubuntu-touch branch `a50-618-daily`.

## "Right password, but the phone does not connect"

- Owner's report: an office guest network (WPA2, 2.4 and 5 GHz) refused, a Pixel connects.
- Cause: NetworkManager had saved and tried the network on **`p2p0`**. That device says it is a station, but the driver refuses to connect with it
  ("Association request to the driver failed", three rounds in the log). The password was right: the same saved network moved to `wlan0` connects at once,
  10 of 10 pings, and again by itself after two restarts.
- Not new: 2 other saved networks were pinned to `p2p0`, and 9 to `swlan0`, the second station of the 4.14 kernel, which 6.18 does not have. This can
  explain part of the older Wi-Fi trouble on both kernels; that is not proven.
- The other entries were left as they are: every network with a successful connection on 6.18 has its own `wlan0` entry.
- Kernel fix in `rys` (= `ryr` + this): `p2p0` is not registered unless `CONFIG_SCSC_WLAN_P2P_NETDEV` is set. Access point and Wi-Fi Direct group
  modes stay. Samsung's `CONFIG_SCSC_WLAN_STA_ONLY` was not used, because it also removes the hotspot.

- `rys` (c8ae6a21f, BOOT c4c4c625b61388db, DT a82369196921262b) flashed: all normal checks pass, 0 faults. `p2p0` is gone. A network saved without a
  device name goes to `wlan0`: connected, 5 of 5 pings.

## Hotspot, first test on 6.18 (`rys`)

- Works on channels 1, 6, 11 and 36; on channel 6 the laptop sees it at full signal. No device joined it yet.
- Fails on channels 12 and 13, 13 twice: the firmware answers "invalid parameters" (0x0026). NetworkManager picked channel 13 by itself when no channel was given.
- The driver's own rules forbid starting a network on 12 and 13 and mark 52-144 as radar channels, but the kernel's channel list shows neither mark. Open.
- Not compared with `ryr` or stock.

### Cause and fix (`ryt`)

- cfg80211 asks the old CRDA helper, which the phone does not have, waits 3 s and then returns all channels to their original marks. Proven on `rys`:
  18 marks, `iw reg set US`, 6 s later 0. The kernel repeats such a request at the start, which fits the marks being gone after a normal start.
- Fix: the driver owns its channel rules (`REGULATORY_WIPHY_SELF_MANAGED`), f00816f38. Our old work item for the locking problem of M9.3 is gone.
- `ryt` (BOOT 2a006ca64a1dcdf5, DT a82369196921262b): normal checks pass, 0 faults. 18 marks after the start and after a country request. Hotspot starts
  with no channel given, on 2.4 GHz and on 5 GHz; Wi-Fi reconnects afterwards. Test: `tools/m15/wifi_channel_rules.sh`. No device joined the hotspot yet.

## Memory card message at every start

Not a kernel fault. `ciborium` lists all storage when the desktop starts and reports the card as new. The kernel finds it once at 2.1 s. For the Ubuntu Touch list.

## Battery drain with the screen off, first look (`ryt`)

- 25 s with the screen off, charger connected: CPUs more than 99 % idle, camera, video and scaler blocks off. Software is not the main user.
- The memory clock never goes below 1014 MHz, because our table ends there. Stock goes to 419 MHz with the GPU at its lowest speed. INT, DISP and AUD stay
  at the bootloader's speed; stock's INT goes to 100 MHz.
- `ryu` = `ryt` + stock's low memory levels, used only with the panel off (bfcfd790b). Test in one unplugged session: `tools/m13/drain_phases.sh`.
- Open: stock also raises the memory speed with the CPU speed, and on request of the modem. Neither is connected; the modem has not asked so far.
- `ryu` (BOOT 40c43a251030604e, DT 76bf8531906f4ca8): memory at 419 MHz with the panel off, 1014 MHz with it on. Normal checks pass, but one of three camera
  shots reported a failed capture.
- **Not caused by the slow memory:** on `ryu` the front camera also failed 1 of 14 photos with the memory measured at 1014 MHz all the time. An older, rare
  fault. The commit text of 051ec0b40 suggests otherwise; this note is the correct one.
- Found on the way: the camera driver's memory requests were not connected to anything. Stock's table asks for 1352 MHz for the front preview and 1794 for the photo.
- `ryv` = `ryu` + those requests (051ec0b40, BOOT f60d0a25446172c8, DT ecd3818e2fd1ec05): normal checks pass, 0 faults. During a front photo with the panel
  off: 1352 MHz preview, 1794-2093 MHz photo, back to 419 MHz.
- Video codec, scaler and JPEG have no such request: with the panel off they run at 419 MHz, only slower.
- Mistake during the test: one read-only `dd` on the internal storage partition `sda32`, against our rule for raw access. It ended at once; nothing was written.
- 40 front photos in a row on `ryv`, panel off: 2 with a failed capture, also with the fast memory. So `ryv` does not cure the rare fault; loose end.

### Unplugged measurement on `ryv` (screen off, awake, Wi-Fi and modem on, 6 phases of 52 s, 13 samples each)

| Memory | mean of the three phases | lowest samples |
|---|---|---|
| 419 MHz | 159, 174, 168 -> 167 mA | 149 mA |
| 1014 MHz | 174, 174, 173 -> 174 mA | 152 mA |

- **The memory speed is not the main cause:** it saves about 7 mA. About 150 mA are drawn all the time.
- A73 cluster power-down: 47-54 successful and about 153 refused requests per second, powered down 40-48 % of the time. In the C3 test of 6 December it was
  74 % successful and 58 % of the time, and C3 was worth about 30 mA there.
- Wakeups: no single source. 138 scheduler ticks/s, 32 delayed-work timers/s, 27 remote wakeups/s from idle; `secure_storage`, `wlbtd` and keymaster restart loops.
- Next: Wi-Fi, modem, A73 cores and the restart loops switched off one at a time: `tools/m13/drain_parts.sh`.

### One part off at a time (`ryv`, unplugged; the cable came back during the A73 phase)

| Part off | mean | lowest |
|---|---|---|
| nothing (3 phases) | 173, 180, 418 mA | 149 mA |
| Wi-Fi | 152 mA | 149 mA |
| modem (both SIM slots offline) | 154 mA | 149 mA |
| A73 cores (5 min mark, cable back) | not valid | 149 mA |

- About 150 mA stay whatever is off, so it is a block that is always on, not activity. The meter is not the reason: conversion and slope registers (`0x887D`) are
  as on stock, and stock's offset for a full battery is disabled for the A50.
- **Measuring without unplugging:** charger operation mode 0 (register 0x14, stock's "buck off") runs the phone from the battery with the cable in:
  `tools/m13/battery_only.py off|on`.
- VIPX switched off by hand (`0x118640e0`): lowest 160 -> 158 mA. No gain worth mentioning.
- **INT runs at its top level all the time:** `vdd_int` reads 812500 uV, which is level 0 (667 MHz) of the firmware's table. Stock's default is 100 MHz at
  587500 uV, and users such as UFS ask for more (533 MHz). To be measured with `ryw` (test only, INT as a devfreq device, starts at 667 MHz).

### INT levels and CPU cores (`ryw`, battery only with the cable in)

`ryw` = ryv + INT as a devfreq device (kernel 00698061b, BOOT c068f7881a482e5f, DT a1af937fdddda1ad), test only. Normal checks pass, 0 faults.

| INT | vdd_int | lowest / median of 6 |
|---|---|---|
| 667 MHz | 812.5 mV | 164 / 164 mA |
| 533 MHz | 743.75 mV | 162 / 165 mA |
| 400 MHz | 681.25 mV | 159 / 161 mA |
| 667 MHz again | 812.5 mV | 165 / 171 mA |

INT saves about 5 mA down to 400 MHz. 200 and 100 MHz are not tested.

| Cores on | lowest of 5, screen off |
|---|---|
| all | 162 mA |
| A55 only | 159 mA |
| only CPU0 | 159 mA |
| all again | 159 mA |

- **The cores are not the reason**, so the refused cluster idle of the A73 is not either.
- Two invalid runs before this: (1) charger mode 0 looks like an unplugged cable and lights the screen, the script now waits until it is off again; (2) binding the
  touch driver with the screen dark leaves the controller on, it then floods interrupts (1542/s). In normal use the driver switches it off with the panel.
- **Missing against stock: SICD**, the idle mode of the whole chip. Stock lists it (`sicd`, residency 3 ms, A55 cores) and enters it when all cores are down and
  the blocks of its idle list are idle: I2C, SPI, UFS, SD card, USB, DSIM, and the power domains CAM, ISP, VIPX, G2D, G3D, MFC. 6.18 never enters it (left out in
  M12.7a), and G3D and VIPX are never off. `ryx` (ryw + the sleep test driver, branch `a50-6.18.70-idletest`) measures what it is worth: `light=1` (CPU0 down) against
  `light=2` (SICD), everything else equal.

### Cause found: the internal storage never sleeps (`ryx`)

`ryx` (ca1d541ad on `a50-6.18.70-idletest`, BOOT db880229ef3e6eb6, DT a1af937fdddda1ad): normal checks pass, 0 faults. Battery only with the cable in.

| State | mA |
|---|---|
| awake, screen off | 158, 158, 236 |
| system suspend up to the last step, only CPU0 powered down (`light=1`), 11.5 s and 15 s | 79 and 70 |
| `pm_test=freezer` (apps frozen, sound DSP off), 13 s | 294 and 408 |
| `pm_test=devices` (device drivers suspended), 13 s | 89 |

- The drop comes with the suspend of the devices, not with the cores, the apps or the sound DSP (which runs all the time awake; stock has the same rule,
  `ABOX_QUIRK_OFF_ON_SUSPEND`). The freezer values are higher than the awake ones; not looked into.
- UFS: no clock gating, no runtime suspend, all LUNs `control=on`, link in HS-G3 FAST mode all the time. Left off in M3.5 ("hibern8 tables unported") and never
  taken up again. Stock has clock gating with HIBERN8.
- Runtime PM of the eight LUNs over sysfs (500 ms), screen off, 12 s each: may sleep 459, 108, 108, 131 (first value: still settling) / always on 159, 159, 159, 187 /
  may sleep **84, 79, 79, 90**. No storage errors. Stock: about 72 mA (M13.1).
- **Fix** d9512762b: `UFSHCD_CAP_RPM_AUTOSUSPEND` for the 9610 (after 2 s: device SLEEP, link HIBERN8, PHY off), as Qualcomm and MediaTek. Image `ryy` = ryv + this.
- `light=2` (SICD) was refused by the firmware (-22) on ryx: 2d5567af2 (cluster power-down with its last core) was missing on 6.18.70; it is on the test branch
  now, not tested. SICD stays an option for later, it is not needed for this step.
- Test traps: the torch driver writes "charge" to the charger when it suspends (detach it for such a test); a stale result file looked like a new one (delete it first).

### `ryy` = ryv + runtime autosuspend of the UFS (d9512762b, BOOT 2615a129fd497bb4)

Normal checks pass except one video test ("no end in time", to be repeated). 12 wake-ups: 1 MB each read back correctly, 73 to 130 ms. Screen off: 89 mA while the
storage sleeps, but it slept only 3.6 of 21 s (110 s after the start): each small write keeps it awake for 2 s.

`ryz` = ryy + stock's way: HIBERN8 and clock gating between requests, with the PHY values of `ufs-cal-9610.c` (b2dc81a54, 5c1abedd6, BOOT 277d0b778affb292).

`ryz`: all normal checks pass, 0 faults. The three methods on one image, switched over sysfs (`tools/m13/ufs_sleep_modes.sh`), screen off, 5 samples each:

| Method | mA | wrong data (6 x 1 MB) | first 4 KB after a pause |
|---|---|---|---|
| none | 209, 209, 204, 204, 230 | 0 | 70 to 91 ms |
| link sleep between requests (stock's way) | 83, 121, 130, 137, 139 | 0 | 68 to 83 ms |
| runtime suspend after 2 s | 163, 162, 162, 89, 89 | 0 | 77 to 96 ms |
| both | 140, 83, 83, 109, 109 | 0 | not measured |

- Both stay on. Waking costs nothing measurable; the 70 to 90 ms are the start of `dd` itself. All error counters of the UFS host are 0.
- The video failure on `ryy` was the 20 s limit of the test: the clip takes 12.1 to 20.6 s in every mode, also without any storage sleep. Why it varies so much is open.
- "faults 3" of the script were the three `dme-set ... failed` lines of every start since M3.5; the pattern is corrected.

## Front camera: the rare failure is a 3 s wait of our kernel

45 starts in a row on `ryy`, 1 failed: first frame after 3.0 s, photo good. `fimc_is_itf_stream_on()` spins with `udelay(100)` for up to 3 s until the shot thread has
prepared the first frame. In the failed start the log stops in the middle of that preparation and goes on 3.00 s later, after "stream on NOT ready". The kernel is
built with `PREEMPT_NONE`, so a thread queued on the same CPU cannot run before the spinning ends. Stock has `CONFIG_PREEMPT=y`.
Fix 3ea4db7df: sleep in the loop. Image `rza` = ryz + this. The older failures ("failed capture", few frames) may be the same fault; to be checked with a long run.
`PREEMPT` itself (parity row G20) stays open; this fault is an argument for it.

## Wide and depth cameras: no fault known

The loose-end lists since 2026-12-27 say "wide/depth pictures dark". That is a copying mistake: `log/2026-12-27-m17.2-camera.md` says the rear pictures are black because
the phone lay on its back. Both cameras deliver pictures. Left to do: one look at a picture taken with the phone held up.

## WPA3: the driver does not say which login methods it knows

- `iw phy`: "Device supports SAE with AUTHENTICATE command". wpa_supplicant 2.11 is built with SAE. Its D-Bus list `KeyMgmt` has no `sae`, so NetworkManager never offers WPA3.
- Cause (wpa_supplicant 2.11, `driver_nl80211_capa.c:1468`): a driver without a list of AKM suites gets a default list, and that has SAE only for drivers which do the
  authentication frames themselves (SME). Ours connects in firmware and asks user space for the SAE exchange (`external_auth`), so it must send the list.
- Fix: `wiphy->akm_suites` in `cfg80211_ops.c`. The byte order of the SAE request to user space is the old one, wpa_supplicant and `nl80211.c` accept both.
- Proof still needs a WPA3 network. None is in range at the office.

## `rza` and `rzb`: front camera fixed, preemption on

- `rza` (3ea4db7df, BOOT 593433862b1fddc1): normal checks pass, 0 faults, **60 of 60 front camera starts pass**.
- `rzb` (same source, `CONFIG_PREEMPT=y` as stock and gki_defconfig, BOOT d91685c04a9c933f): normal checks pass, 0 faults, no "scheduling while atomic", no RCU stall,
  **40 of 40 front camera starts pass**. Together 100 of 100 with the fix, 44 of 45 without. The four `iommu.c:612` warnings at start are known since M8.1.
- Parity row G20: preemption done, hardware watchdog still off.

## What keeps the phone awake with the screen off (`tools/m13/idle_activity.py`, rzb)

- **My own logins spoiled the numbers.** Asking every 3 s over SSH whether a test is done costs 838 context switches/s, 283 processes and 4.4 MB of writes in 40 s.
  Without logins: 266 switches/s, 77 processes, 0.6 MB, CPUs idle 99.6 % of the time. The storage table above (83 to 140 mA) was polled every 5 s, so the real
  values are lower. Rule: no login during a battery measurement.
- `wlbtd` (Wi-Fi dump collector, exits 0) and `secure_storage` (needs TEEGRIS, ADR-0004) restart every 5 s, and `hwservicemanager` asks for keymaster every second.
- Graphics block (G3D) off: put back. With all devices suspended and G3D on the phone draws 70 to 79 mA, stock 72, so there is little to win.

**Undisturbed current on `rzb`** (`tools/m13/quiet_current.sh`, 9 samples each, 5 s apart): 83 95 87 138 83 116 85 83 84 mA, median **85**. With both restarting
services stopped: 87 85 88 100 121 84 83 83 158, median 87, so the restart loops cost nothing measurable and stay. Stock about 72.

## `rzc`: WPA3 offered, hotspot fine

`rzc` (fe5502076): normal checks pass, 0 faults. `sae` is now in the `KeyMgmt` list of wpa_supplicant, office Wi-Fi and hotspot (automatic, 2.4 and 5 GHz) work as before.
Not proven with a real WPA3 network yet.

## `rzd`: test code removed, 12 restarts

- 663 lines of bring-up test code removed (`reference/m18-cleanup`), charger work stops while the I2C bus sleeps. Normal checks pass, 0 faults.
- Restart loop (`tools/m17/start_loop.sh`): 10 real restarts, desktop after 30 to 34 s, no hang, 0 faults. Commands 3 and 8 did not restart the phone: the login took 2 to 3 s
  and the 10 s limit of the script cut the connection before `systemctl reboot` ran. Not a kernel fault. The rare desktop hang did not show, it is not proven gone.
- In 19 of 20 starts repowerd logs D-Bus timeouts towards logind from about second 40 on (see below).

## USB accessories work: `rze` to `rzi`

- `rze`: controller can change its role, PHY host settings, USB drivers of the stock configuration. Host mode and back without an accessory works.
- `rzf`: 5 V output (5.1 V, 0.9 A, off on overload, never against another supply) and dual role with Try.SNK, so a laptop stays the host and the supply.
  20 of 20 forced reconnects end as sink and device; with source forced 5 of 5, once really attached as the source and backed off without 5 V.
  The video check once missed its 20 s limit, then passed three times (8, 11, 19 s).
- Owner test 1: mouse got 5 V but was not seen. The MUIC leaves the data lines open without outside VBUS (0x06 = 0). Stock connects them by hand. Fix in `rzg`.
- Owner test 2: after the mouse was unplugged the controller stopped answering ("HC died"), the keyboard was not seen. The xHCI driver then waited 5 s with interrupts off:
  UFS and I2C timeouts from 832 to 837 s, both recovered. Two wrong settings in host mode: `U2_FREECLK_EXISTS` set in spite of the quirk, and no reference clock period
  (the controller node had no clock). Both corrected by hand on the running phone, then in the kernel (`rzh` has only the first, `rzi` both).
  Which of the two stops the freeze was not separated.
- **`rzi` (d531f4496, BOOT 0fab3b96bb09d39d, DT a1665fbd42103923): owner round passed** without any manual help: mouse, keyboard, pendrive (118 GB, high speed), one after the other in
  the same adapter, laptop afterwards. 0 faults, no freeze in two swaps. Nothing was written to the pendrive.
- Open: "Host halt failed, -110" when leaving host mode, in all variants, without effect so far. USB sound, network, hub, fast charging and accessories above 0.9 A not tried.
- Tools: `tools/m12/usb-host/`.

## Slow answers around second 40 of the start: load, not a blocked kernel

One start of `rzi` sampled every 0.8 s from second 28 to 64: no task blocked for long, logind waits in epoll, load 4 to 6. All CPUs together are 85 to 90 % busy at 28 to 33 s and
60 to 90 % at 43 to 48 s while the desktop, media scanner and thumbnailer start, 11 % from 51 s on. The timeouts of repowerd come from user space. Not compared with stock.
Side finding: `irq/115-mip4_ts` is in an I2C transfer in nearly every sample and has used 4 s of CPU time after one minute: the known touch interrupt flood until the first
touch. The journal of this system holds no kernel messages, so it cannot be searched for old kernel faults.


## `rzj`: touch controller no longer floods the CPU

037d3f8fe: 4,215 interrupts in the first minute without a touch, 236,747 before (stock about 265,000), touch thread 0 s of CPU time. Normal checks pass, 0 faults.

## `rzk`: discards inside userdata, USB PHY rails

- The write guard refused every UNMAP, so the storage never learned which blocks are free. New rule in `ufshcd.c` (6c2121c31): one descriptor, block layer only, whole range
  inside userdata; everything else is refused as DATA PROTECT. Tested on the laptop first: `guard_unittest.py` 0 wrong decisions, all broken variants caught,
  `sense_unittest.py` extended. Self-test on the phone passes. The allowed range equals the real partition (0x1c8700-0xee42ff).
- Small test: 30 files between 30 deleted ones intact, rewriting trimmed space intact. Full `fstrim /userdata`: 38.9 GiB in 5 s, checksums of both system images, the
  Android data and the backup folder the same before and after (caches dropped). No I/O error.
- `vdd_ldo12/14 failed to disable` is gone: the rails are marked always-on, as nothing on stock switches them. No PMIC write.
- `tools/m18/parity_check.sh`: 27 of 28 pass, the open one is sleep (KI-01).

## `rzl`: final candidate

`rzk` + two clock nodes moved so that the plain board file builds (device tree content compared: equal) + scaler binding. `reproduce/current` refreshed with
`tools/refresh_current.py`. Wi-Fi speed on 5 GHz: `tasks/M15.2-wifi-performance.md`. Device-tree check: `docs/13-code-review.md`.

## Wired headset (M15.4) on `rzk`, owner present

`tools/m15/headset_test.py`: beeps left, right, both heard; voice recorded at about -21 dBFS over -53 dBFS background, played back clear. Tap test: knocks on the phone
were also recorded, but only the headset input is on in the codec (IN1/BST1; main and second microphone off), so they came through table and cable. Unplug and plug in
were logged at once. The headset has no buttons. 0 faults.

## Public build of `rzl`

Built from a clean clone with `tools/reproduce_a50.py`: source tree, start-up files, `dt.img` and `dtbo.img` are equal to `rzl`. BOOT 66595490be5d0aea (path in the
configuration differs, as expected). On the phone as `rzp`: next step.

## `rzp`: the public build on the phone

BOOT 66595490be5d0aea, DT 99dff7280b50a4a8. All normal checks pass, 0 faults, `parity_check.sh` 27 of 28 (sleep, KI-01).
**Open:** after this start the headset reads "nothing plugged" (AJD1_CTRL 0x0211: JD1 says out, JD2 does not). Not known whether it was still plugged in. If it was, a
headset plugged before the start is not detected. Stopped here at the owner's request.

## Drivers in use on `rzp`

76 drivers bound on the platform, I2C and MMC buses, each matched to its source file and compared with the ACK base 8591b9b10:

| Origin | Count |
|---|---|
| Mainline, unchanged | 13 |
| Mainline, extended for the 9610 or the A50 | 19 |
| From public kernel patches or later mainline (CMU, ACPM clocks) | 2 |
| Written new for this port (display, sound card, GNSS, temperature, S2MPU09, S2MPB03, SM5713 battery, Type-C, torch) | 9 |
| Samsung, ARM or NXP vendor source ported to 6.18 (camera, sound DSP, modem, Wi-Fi core, sensor hub, Mali, JPEG, scaler, amplifier, grip, USI) | 33 |

Not on these buses, so not counted: Wi-Fi network part, Bluetooth, sensor drivers behind the hub (vendor source) and MTP. No closed code is linked into the kernel; it carries
three firmware files (ACPM voltage plugin, two for the sensor hub), other firmware comes from the vendor partition.

## Video recording (parity G22, M17.3): first test on `rzp`, owner at the phone, 21:51

- Camera app, record: the file has 3232 bytes, no picture. The same at 17:05, before this test.
- Path: app -> libhybris -> Android `camera_service` (StagefrightRecorder) -> `OMX.Exynos.AVC.Encoder` -> `/dev/video1` (mainline `s5p-mfc`).
- First error: `exynos_v4l2_querycap: unsupported capabilities`, `MFC_Encoder_Init: Failed to QueryCap`. Stock's driver reports VIDEO_CAPTURE, VIDEO_OUTPUT, both
  _MPLANE variants and STREAMING, mainline reports VIDEO_M2M_MPLANE and STREAMING. Before it: version queries by G_CTRL fail with EINVAL.
- Follow-up: `camera_service` reads a null pointer in `MediaCodecSource::Puller` and is started again by Android. No kernel fault.
- More would follow: 222 of the 239 control numbers of stock's encoder driver appear in the library (all codecs together, found by `tools/m17/omx_controls.py`), 164 of them are
  not in mainline's encoder. How many H.264 recording really sets is not known.
- So it is a kernel gap: Samsung's library needs Samsung's V4L2 interface. Recording in the app was also reported frozen on stock; whether the app works
  with a complete driver is open.

### Way A (owner's decision): the vendor library's V4L2 interface in the mainline driver, `rzq` and `rzr`

- Samsung's encoder library source is public (LineageOS `android_hardware_samsung_slsi-linaro_openmax`); it fits the calls found in the phone's library.
- Hands-free test: `tools/m17/vidrec.c` (camera -> encoder surface -> MP4, through Android's own services). On `rzp` it fails with the app's error (0x80001000);
  with Android's software encoder it passes (720p, 30.0 pictures/s). So it tests the right thing.
- `rzq` (381e611f6): plain capture/output capabilities, the missing controls (only "off" for features the driver lacks), end of stream from the
  source flag control, chroma size as Android allocates it (1088 -> 1080 lines at 4K), H.264 level up to 5.1. Only on Exynos9610.
  Result: pictures arrive (107 at 1080p, 76 at 4K), but wrong timestamps and no end of stream: the library's frame tag was missing.
- `rzr` (a8569c58f, BOOT cab5b957e731b3ea): frame tag through the firmware's picture tag registers. Normal checks pass, 0 faults.

| Test on `rzr` | Result |
|---|---|
| 1080p, 4 s | 107 pictures, 30.0/s, 17.3 Mbit/s, end seen, PASS |
| 4K, 4 s | 106 pictures, 29.7/s, 35.3 Mbit/s, end seen, PASS |
| 10 recordings in a row, both cameras | all end cleanly, 0 faults, MFC off afterwards (test said FAIL: its limit was too high for 1 s, corrected) |
| Decode a 1080p recording in software | 106 of 106 pictures, 0 errors |
| Plain V4L2 encoder, 720p | H.264 43.5 dB, HEVC 42.2 dB, 30 of 30 pictures |

- Not covered: bit rate and frame rate changes during a recording (accepted, without effect), encoders other than H.264 in the library, the Camera app itself.

### Camera app on `rzr`, recorded by the owner, 22:24

- The app saved a complete file: H.264 3840x2160 and AAC sound, 8.09 s each, 173 pictures, 25 MB. No kernel fault. Before: 3232 bytes.
- 21 pictures/s on average: the intervals are only 51 ms (100 times) and 41 ms (73 times), no doubled ones. So no picture was dropped; the app allows 8-30/s
  and the camera chose longer exposure (evening, indoors). 30/s in bright light with the app is not tested yet.
- Owner: the picture kept moving while recording and the app stayed open. **Playback on the phone is choppy, picture and sound.**
- **New finding:** two seconds later `OMX.Exynos.avc.dec` was started for the new file and failed the same way as the encoder before:
  `MFC_Decoder_Init: Failed to querycap`. Samsung's decoder library needs its interface too; the change so far covers only the encoder.

### Why playback is choppy, measured on `rzr` with the owner's file (pictures only counted, nothing copied)

| Decoder | 173 pictures of 4K | Pictures/s | Processor time |
|---|---|---|---|
| Processor, FFmpeg, all 8 cores | 9.15 s | 18.9 | 51.4 s |
| Our chip driver, FFmpeg `h264_v4l2m2m` | 4.18 s | 41.4 | 0.54 s |

- The recording has about 21 pictures/s, so the processor is too slow. The Media Player (Qt with FFmpeg) uses only the processor.
- **Correction:** I had blamed Samsung's decoder library. The Media Player does not use it, so its support cannot fix this playback. The fix is in the
  Ubuntu Touch image (Qt must prefer `*_v4l2m2m`, a udev rule for `/dev/video0`), already listed in `docs/10-after-kernel-plan.md`. Samsung's library matters for Android apps.
- Recording options: the camera offers 3840x2160, 1920x1080 and 1280x720; fixed 15, 20, 24, 30 pictures/s and ranges from 8-30 to 15-30. No 60 at 4K or 1080p; 60-120
  only at 1280x720 in the special high-speed mode of the main camera. 21/s is not a setting, it is 8-30 in low light.

### `rzs` (993dd75be, BOOT 779e0d0dc24e91fd): the format list of the camera nodes ends

- Found by the way: FFmpeg asks every video node for its formats. 20 stubs of the camera driver answered "one more" for ever. The test looped, the kernel
  wrote the same warning until our log follower (`/run/a50-m64/kernel-follow.txt`, test image only) had filled `/run` (345 MB). Emptied; services recovered.
- Fix: the stubs return -EINVAL. `rzs`: all 43 nodes end their list, no warning, 0 faults. The software decoder in `viddec` passes (300 of 300 pictures).
- The two front cameras "FAIL" in the flash check: in the dark (brightness 5 of 255) they give 8 pictures/s, and the test wants more than 30 in its window.
  Photos arrived, no errors.
- `tools/m17/viddec.c` (new): decodes a file through Android's codec service and hashes each picture. On `rzs` `OMX.Exynos.avc.dec` fails at the start, as in the apps.

### `rzt` (cfd0ceeab, BOOT 70d47daa0ec8c9cb): first version of the decoder interface

- Normal checks: chain rc 0, 0 faults, sound and JPEG pass; front cameras too dark again (1 of 255).
- `OMX.Exynos.avc.dec` starts now and takes 3 packets, then `VIDIOC_REQBUFS` for the input buffers fails: the old check "only MMAP" at the top of
  `vidioc_reqbufs()` was still there. Fixed next.

### Wi-Fi does not join a WPA2+WPA3 access point (owner changed the router)

- The phone chooses SAE; the firmware refuses the join at once with result 0x28, invalid information element. No password exchange takes place, so the
  password plays no part in this error.
- Ruled out: the RSNXE element. With `SaePwe=0` in wpa_supplicant it is not sent, same result (set back to 2).
- **Cause:** wpa_supplicant 2.11 sends `WPA Versions 0x4` (`NL80211_WPA_VERSION_3`). The scsc driver copies the RSN element only for exactly 2, so the request
  carried no security element. Stock has the same line; Android's supplicant sends 2. Every WPA3 join must have failed.
- Two more faults on the same path: NetworkManager asks for open authentication when the profile allows PSK and SAE (the driver must follow the key
  method), and the external authentication request sent uninitialised stack memory as `mld_addr` (field is new since 4.14).
- Fixes: 314363cc9 and 76de6b20f, image `rzu`.

### `rzu` (76de6b20f, BOOT 6444aedd41a0c3b2): WPA3 works, 2026-12-29 00:06

- The SAE exchange runs now. The older saved profile (WPA2/WPA3 mixed) is refused by the access point at the confirm step, status 15: it still holds the old password.
- The WPA3 profile joins: SAE, 5805 MHz, 15 of 15 packets to the router, internet and name lookup work. First WPA3 join on 6.18 (closes the open part of G1, M12.10).
- After the restart into `rzv` the phone joined the WPA3 network by itself, less than a minute after switching on.

### Decoder library: `rzv` crashed, `rzw` showed why, 2026-12-29 00:20

- `rzv` (733338ad3, buffers can be requested): the decoder test stopped the kernel, Download mode. The console-ramoops file on the phone is an old
  one of the stock system; 6.18 keeps no crash log.
- `rzw` (37026914e): new parameter `exynos_iommu.panic_on_fault` (default on, as before). Switched off for the test, the SysMMU reported
  `[READ] ... FAULT occurred at 0xfe500000`, then the storm limit stalled the chip. The phone still went down later, during the chip's reset, so there is one try per start.
- Ruled out by trace (iommu, v4l2 and vb2 events): the buffer was mapped at 0xff100000 all the time, no unmap. Its entry is `lv1 0xdcb0022`: section, **write only**.
- **Cause:** vb2 maps an imported dma-buf of a capture queue for writing only, but the firmware reads decoded pictures as references. The driver's own buffers are
  always mapped for both, so the MMAP decoder never showed it.
- Fix: `bidirectional` for the decoder's picture queue, 6a771af12, image `rzx`.

### `rzx` (6a771af12): decoding runs, but not always correctly, 2026-12-29 00:27

| Test, own 1080p recording, 300 pictures | Result |
|---|---|
| Copied out (`buffer`) | 300 of 300 identical to the software decoder, 70 pictures/s |
| Screen path (`surface`), full speed | mostly 53 of 299-300 right, wrong from picture 3 on; once 300 of 300 |
| Screen path with event tracing (slower) | 300 of 300 |
| Software decoder on the screen path | 300 of 300 |

- 0 faults. The sound check failed once right after the start and passed 3 of 3 later.
- The wrong pictures differ in whole 16x16 blocks (17 % of them), not in cache lines: the chip got a wrong stream or references, the reading side is fine.
- **Cause:** the library writes the stream into a cached dma-buf and does not flush it. 4.14 vb2 unmapped and mapped a dma-buf for every buffer and the exporter
  flushed then; 6.18 keeps the mapping. Copying or tracing evicted the data by chance, so those runs passed.
- Fix: flush in `buf_prepare` of the decoder's input, image `rzy`. (A first `rzy` with trace points was stopped and never flashed.)
- **To check:** the encoder's input has the same pattern when an app writes pictures by processor. Camera recording is not affected, the camera writes there.

### `rzy` (19e3351af): Samsung's H.264 decoder library works, 2026-12-29 00:41

Flash checks: 0 faults, sound and JPEG pass. `tools/m17/viddec_compare.sh`, every picture compared with the software decoder:

| Clip | Path | Runs | Right pictures | Pictures/s |
|---|---|---|---|---|
| 1080p, 300 pictures | screen | 5 | 300 of 300 each | 61-125 |
| 1080p | copied out | 1 | 300 of 300 | 154 |
| 4K, 74 pictures | screen | 4 | 74 of 74 each | 59-71 |
| 4K | copied out | 1 | 74 of 74 | 46 |
| 1080p with seek | both | 14 | order and count right (contents not compared) | 78-127 |

- Recording with Samsung's encoder still passes: 1080p 29.2/s, 4K 28.8/s.
- Once in 14 seeks: `Interrupt (ctx->int_type:0, command:13) timed out`, a wait of 2 s. By reading the code: `stop_streaming` marks the context aborted, the frame's
  interrupt sets the wait condition and its own `try_run` clears it again. The same code is in mainline 6.18.70, so this is an upstream candidate.
- Next image `rzz`: that fix, and the cache sync for the encoder library's buffers (pictures in, stream out), which had the same gap as the decoder.

### 720p failed with every codec, 2026-12-29 00:48 (`rzy`)

- Synthetic clips (testsrc2 with noise, 1280x720, 120 pictures: H.264 with B pictures, HEVC, VP8, VP9, MPEG-4): no picture at all, `VIDIOC_QBUF` EFAULT.
- vb2 debug: `failed to attach dmabuf`, the stated length is larger than the buffer. The library states the driver's plane sizes:

| 1280x720 | s5p-mfc | 4.14 | buffer from the allocator |
|---|---|---|---|
| luma | 942144 | 921856 | 946176 |
| chroma | 491584 | 461056 | 475136 |

- `calc_plane` rounds the height of small pictures to an even number of macroblocks; 4.14 does not for linear pictures. 1080p and 4K are not rounded, so they worked.
- Fix 31bacc0fb: 4.14 sizes when the library runs the queue. Image `saa` (= `rzz` + this).
- 4K recording speed on `rzy` before the encoder buffer sync, for comparison: 28.8, 29.3, 28.9 pictures/s.

### `rzz` (dfc1b291b) and `saa` (31bacc0fb), 2026-12-29 00:51 and 00:57

- `rzz` (stop signal, encoder buffer sync): 0 faults, sound passes. 4K recording 29.2 and 29.2/s, 1080p 29.2/s, same as before. Decoder: 1080p 2 x 300 of 300, 4K 74 of 74.
- `saa` (plane sizes), 720p clips copied out (`buffer`): H.264, HEVC, VP8, VP9 120 of 120 identical to the software decoder, 90-134/s. MPEG-4: 120 pictures,
  picture 5 differs in 0.8 % of the values by at most 2 of 255 (69 dB), rounding of the inverse transform, which the standard allows.
- `saa`, 720p on the screen path: still EFAULT. The library asks `VIDIOC_G_FMT` before it switches to its dynamic buffers, so it still got the old sizes.
  Next fix: the 4.14 sizes always on this chip, as in 4.14.
- **Memory speed:** during decoding `bus-mif` stays at 419 MHz, 4K ran at 27-34/s. The bus is passive on the GPU and s5p-mfc asks for nothing; 4.14 asks for 845 MHz
  or more at 4K30 (`mfc_qos_table`). The runs above 100/s at 1080p on `rzy` were probably phases with a faster bus (unverified, not recorded then).
  Image `sab` (971ccedd8) counts the macroblocks and asks for the 4.14 level.

### `sab` (971ccedd8): memory speed for the video chip, 2026-12-29 01:05

0 faults, sound passes.

| Clip, Samsung's library | Before (419 MHz) | `sab` | Memory on `sab` |
|---|---|---|---|
| 4K, screen path | 27-34/s | 47-58/s, 74 of 74 right | up to 1539-1794 MHz |
| 1080p, screen path | 60-83/s | 87-127/s, 300 of 300 right | up to 1014 MHz |

- Before and two seconds after decoding: 419 MHz, so the request goes away.
- 4K recording: 28.8/s, as before; the camera asks for the memory itself.
- The ordinary V4L2 way (`mfc_decode_test.py`): H.264 720p 120 of 120 and 720x486 60 of 60 identical.
- Seeks with the stop signal fix: 5 of 5 on `rzz`, 6 of 6 on `saa`, no wait timed out (`rzy`: one in 14, the reasoning is in the commit). On `sab` another 16 of 16, 3.0 to 5.6 s each, no wait timed out, 0 faults.

### `sac` (ab22095b8): all formats of Samsung's decoder library, 2026-12-29 01:11

0 faults. Every picture compared with the software decoder, screen path:

| Clip | Right pictures | Pictures/s |
|---|---|---|
| H.264 with B pictures, 720p | 120 of 120 | 198 |
| HEVC 720p | 120 of 120 | 198 |
| VP8 720p | 120 of 120 | 217 |
| VP9 720p | 120 of 120 | 182 |
| MPEG-4 720p | 120 pictures; not identical, allowed rounding (values checked on `saa`, picture 5) | 177 |
| H.264 1080p and 4K, camera clips | all | see `sab` |

- Ordinary V4L2 way: 720p 120 of 120, 720x486 60 of 60 identical.
- **`SOUND FAIL` right after the start on `sac` was the check's fault:** it counted `kauditd_printk_skb: 7 callbacks suppressed` as a sound error; the sound ran
  from 48.7 to 61.4 s. Old rule 1 hit, new rule 0 on the same log. `rzx` failed the same way once, probably the same reason (its log is gone).
- Not tested: H.263, the protected (`.secure`) decoders, 10 bit pictures, a size change inside a clip, HEVC and VP9 at 4K.

- **No memory left behind:** 24 decode runs on `sac` (12 on each path): 32 DMA buffers with 143.5 MB and 110 MB of kernel memory before and after; the video block is off afterwards.
- Remaining work and the comparison with stock rewritten: `docs/14-remaining-work.md`.
- **Public build refreshed to `sac`:** fresh clone of 27c37c1, `tools/reproduce_a50.py` passes, 332 patches. `dt.img`, `dtbo.img` and the start-up files are identical to the
  images on the phone; `boot.img` (35f192bad9a6c414) differs by the folder path in the configuration, as expected. This `boot.img` itself was not flashed.
