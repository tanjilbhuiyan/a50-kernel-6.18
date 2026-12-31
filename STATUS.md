# STATUS

**Independent review, 2026-12-30** ([ledger](docs/13-code-review.md#review-basis-and-resumption) ·
[evidence and checks](log/2026-12-30-m1-m18-review.md)). 13 new findings. Reopened M6-R1 and M11-R1
for the actual `sac` and `saf` startup archives. Repair the two stale helpers and sensor-hub length
checks before the next release. Fix M18 verdicts before counting cold boots. Host scripts 12/14 passed.
No phone or kernel change. Required home skills missing; available Karpathy guide read, gap in log.

Updated: 2026-12-30 03:40, stopped on the owner's request (`sag` + Ubuntu Touch daily of 23 December)

## Now, 2026-12-31: focus tickets

- **Deep sleep (T12), handoff for Codex: `log/2026-12-31-t12-deep-sleep-handoff.md`.** Not solved. The phone has the test image `sat`, not the daily image `saq`. Newer than the deep sleep lines below.
- All remaining work is in 40 small tickets, **T01 to T40** ([index](tasks/README.md)). 32 are needed for the release (order A, B, C, F; group E with the owner). Group D, open drivers, comes after it. T01 and T07 done, T02 fixed (`sal`), T08 was solved since `rvs`; T03 to T06 fixed, images `sam`, `san`, `sao`, `sap` flashed one after another with 0 faults . T10 done: `saq` (release settings) is on the phone, 0 faults, crash test passed. USB drive (2 of 2) and charger (3 of 3) confirmed by the owner, T02 and T08 done. T11 done: beta 2 is published (`v6.18.70-a50-beta2`, image `saq`); a fresh clone built the same source, configuration, start-up and device trees. T12 step 1: guard, wake-up mask, fast cluster and all PMU register differences excluded (13 of 13 fail). Step 2, first try on stock gave no data (stock crashed, Wi-Fi there is unreliable); `saq` is back on the phone, 0 faults. Second try: stock came back from a real deep sleep (5.3 s, memory off 5 times); the events inside it are still missing. **Next: T12 step 2 with `src/m13/boot-stock-apmlog2.img` (built, not flashed; one hands-on step: cable out for 3 min), then T41, T19 to T21.**
- Deep sleep paused before the test without the restart guard (T12). The phone runs `sag`, the image for daily use, again.

## Now, 2026-12-30

- **`sag` = best image for daily use** (6.18.70), 22 h without a fault; the phone has the test image `sak` since 2026-12-31: `saf` + the three fixes the second review asks for before beta 2 (lengths of the sensor hub's packets, modem copy
  script, Android mount script). Start, modem, Android, sensors, Wi-Fi and sound checked, 0 faults. The M18 check scripts are repaired too. `log/2026-12-30-review-fixes.md`
- **Deep sleep works on the test image `saj`** (6.18.70, `log/2026-12-30-m13.6-marks.md`, KI-01): three complete sleeps of 6 s in a row, woken by the clock alarm, storage whole,
  0 faults; Wi-Fi, sound and the modem (slot 2; slot 1 is empty) checked after them. Causes: processor speed before the sleep, storage link and its coherency, access control of the display/audio block.
- The first two are in the kernel branch `a50-6.18.70` (c87ce20f7, 4ed888645), the third in the test driver (`a50-6.18.70-sleeptest`, cf0bcd902). Not in `sag` and not in a release.
- **Open fault, reproducible:** with Wi-Fi or the modem on, the phone does not come back from a sleep in which the memory went down (8 of 8 runs, also with USB off in the sleep and without the marks);
  the guard restarts it. With both off it does. Supposition: they bring the memory up for themselves and the later wake-up of the processor is lost in the APM.
- Grip sensor no longer wakes the phone while it is off (fe70e8405 in `a50-6.18.70`, image `sak` = `saj` + this; the same gap is in stock).
- **Next for M13.6:** one sleep without the restart guard (owner at the keys), the last two differences to stock (wake-up mask 0x0650, order of the big cores), one test each, then an ordered trace of the APM's events; then sleep with Wi-Fi, modem and sensors running; longer sleeps and ten cycles; wake by power key (owner) and by call; current in the sleep; then the clean driver
  without test code, and only then the automatic sleep.
- Open from the review: M12-R4 (high), then M10-R2, M12-R5, M13-R5, M15-R1, M16-R2, M17-R1.

## Now, 2026-12-29

- **Samsung's decoder library works with our driver** (`rzy` to `sac`): H.264, HEVC, VP8, VP9 and MPEG-4, camera clips at 1080p and 4K, seeking.
  All pictures identical to the software decoder (MPEG-4: allowed rounding). `sac` runs on the phone, best image now.
- **Memory speed for the video chip** (`sab`): it asked for nothing, so 4K ran at 27 to 34/s; now 47 to 58/s.
- Two bugs of the mainline driver fixed on the way: a lost end-of-frame signal (2 s wait) and plane sizes of small pictures. Upstream candidate: the first.
- **WPA3 with a real network works** since `rzu`; the phone reconnects by itself (parity G1).
- **Public build = `sac`**, 332 patches, checked from a fresh clone. What remains: `docs/14-remaining-work.md`.
- **First pre-release published:** `v6.18.70-a50-beta1` (= `sac`, source only). Every push is checked on GitHub.
- **`saf` = best image now:** `sac` + hardware watchdog (60 s) + a crash restarts the phone (33 s) instead of Download mode. The crash log survives the restart:
  `tools/m18/crashlog.py`. Details: `log/2026-12-29-release-watchdog.md`. The public build is still `sac`; `saf` goes into beta 2.
- **Deep sleep, not fixed** (KI-01, taken up again, `log/2026-12-29-m13.6-callers.md`): supplies and the firmware's clock switch are not the cause. New lead: the chip
  wakes completely and CPU0 does not come back (3 of 5 readable runs). Next: read the EL3 way back of CPU0, and a restart that keeps the memory.
- Hands-on tests with the owner in the next days, then M18.

## Now, 2026-12-28

- **`rzk`:** storage trim allowed inside userdata only and verified (38.9 GiB, system files unchanged), touch interrupt flood gone, power warnings gone.
- **Wired headset works** (sound, microphone, plug detection; owner). Buttons untested, this headset has none.
- **`rzl` = final candidate** (`rzk` + device-tree clean-up). Public build refreshed: 317 patches; a clean clone gives the same source, device tree and start-up files.
  **It runs on the phone as `rzp`**, normal checks pass, 0 faults. Next: is a headset plugged before the start detected (open), 10 cold boots with the owner, soak, stock
  restore (M18).
- **Video recording**: `rzr` (on the phone) passes the hands-free test at 1080p and 4K, and the Camera app saves a complete 4K file with sound. Open: owner's impression, bright light, Samsung's decoder library. Public build is still `rzp`. (parity G22, M17.3)
- Wi-Fi on 5 GHz about 68/62 Mbit/s; stock never joins 5 GHz, equal on 2.4 GHz. `parity_check.sh`: 27 of 28, the open one is sleep (KI-01).
- **USB accessories work** (`rzi`, d531f4496): mouse, keyboard and pendrive tested by the owner, laptop connection unchanged. Best image now; fallbacks `rzd`, `rzb`.
- `rzd`: test code removed, 10 restarts without a startup hang. `rzc`: WPA3 is offered now, still no proof with a real network.
- **Battery drain, main cause found and fixed:** the internal storage never slept. Screen off, no login meanwhile: median **85 mA** on `rzb`, 160 to 230 before,
  stock about 72.
- **Front camera, rare failure: fixed** (3ea4db7df): 100 of 100 starts pass on `rza` and `rzb`, 44 of 45 before.
- **`rzb` = `rza` + `CONFIG_PREEMPT=y`**, as stock: all normal checks pass, 0 faults. Fallbacks `rza`, `ryz`.
- **WPA3:** the Wi-Fi driver never listed its login methods, so it was never offered. Fix fe5502076 in `rzc`; needs a WPA3 network for the proof.
- Wide and depth cameras: no fault known, the "dark pictures" entry was a mistake (phone lay on its back).
- Measuring no longer needs an unplugged cable: `tools/m13/battery_only.py off|on`.
- `ryv` and before: networks were saved on `p2p0`, which cannot connect; now they go to `wlan0`. The hotspot starts on 2.4 and 5 GHz, no device joined it yet.
  Log of all of this: `log/2026-12-28-loose-ends-swap-wifi.md`.
- Next: touch interrupt flood after the start, other clean-up, M18.
- `ryr` (= `ryp` + headset jack detection + restart into Download mode by command, kernel 2ca09b903), normal checks pass.
  Flashing no longer needs keys: `tools/m13/sleep-tests/flyk.sh TAG`. Jack plugging is untested, the owner has no wired headset now
  (`tools/m15/jack_watch.py`). Log: `log/2026-12-28-m15.4-headset-jack.md`.
- Loose ends: zram swap (2.8 GB) works on the phone and in our Ubuntu Touch branch. New rare fault: the desktop hung once at the start (85 s instead of 25 s).
- Next: other loose ends, then M18.
- **Public builds:** kernel `reproduce/current/` + `tools/reproduce_a50.py` (6.18.70, 317 patches; checked from a fresh clone: source, device tree, start-up files, `dt.img`, `dtbo.img` equal to `rzl`). Ubuntu Touch
  image: branch `a50-618-daily` of our a50-ubuntu-touch, `docs/kernel-6.18.md`; rebuilt from a fresh clone, all 67,248 files as on the phone but 4 install logs.
- **09:05: Ubuntu Touch daily of 23 December runs on `ryp`**, automatic checks pass; the owner's own check is open. The daily of
  26 December is broken (Lomiri does not start). Way back: `/userdata/a50-switch-back.sh`. Log: `log/2026-12-28-ut-daily-20261223.md`.
- **08:46: `ryp` = Linux 6.18.70 + the 24 finished non-sleep fixes is on the phone, all normal checks pass**, idle camera and video
  blocks switch off. Best image now; fallbacks `ryo`, `ryn`. Next: M15.4 (needs a wired headset), then loose ends (new: zram swap).
  Log: `log/2026-12-28-m17.2-linux-6.18.70.md`.

- **Deep sleep is parked as known issue KI-01** (owner decision, `docs/13-known-issues.md`). M13.7 and M13.8 are blocked by it.
- Next: ACK 6.18.70 without the sleep driver, then the Ubuntu Touch 26.04 daily, M15.4 (jack, headset calls), loose ends, M18.

## M13.6 now, 2026-12-28 02:24: `rym` on the phone, full deep sleep does not return

**03:28 update:** phone on `ryn` (82a4a9ec5), healthy. Full sleep still does not wake. Not solved by the A51 mainline projects either. In the light tests with the external
regulator signals off the power processor stops in its DVFS plug-in at memory-up; those runs lacked stock's DVFS tables. Repeated with stock waiting times and
`dvfs_steps=15` (now fixed in `stk.sh`): same hang in 3 of 3 runs, once only at the second memory-up. With the CMU_TOP reset of stock added: same hang (1 run). **Stopped for the day.** Next: find the exact spot inside the DVFS plug-in (test only, from RAM). Details: end of `log/2026-12-27-m13.6-sleep-restart.md`.

- Light sleep returns, also with the media blocks, the pads, the cores, the oscillator or the crystal supply off; wake by clock alarm and timer works.
- Fixed since ryh: DTZPC restore (G3D crash, ryi), stuck APM mailbox wake source (ryj).
- Full SYS_SLEEP with every step of stock (02:21): still dark, restart by hand. The APM event log now survives a restart and shows where the wake stops.
- NEXT: read that log of the 02:21 run, fix what it shows, then power key wake, M13.7, M13.8.
- [Log](log/2026-12-27-m13.6-sleep-restart.md)

## M13.6 latest — rxx Power trial, 2026-12-27

Owner forced restart after darkness. USB SSH confirmed diagnostic 6.18
with both automatic sleep guards masked. One try at uptime 2418, damaged
pending-listed checkpoint recovered. Stock recovery pending owner go.
[Log](log/2026-12-27-m13.6-sleep-restart.md#rxx-single-power-attempt-after-offline-review).

## NEXT (2026-12-27 afternoon)

- M13.6 offline review, owner hold on flashing and sleep. Loaded karpathy-guidelines,
  caveman-compress, linux-phone-porting and reverse-engineer-anything. Outer
  main ahead five, sleep tree clean at 997b4fa80. Last owner report rxx,
  stock recovery pending. Diagnostic patch (`reference/m13-power/m13-test-patches/rxy-cpu-return-stat.patch`, only on the laptop)
  passed git apply --check only. [Evidence and test](log/2026-12-27-m13.6-sleep-restart.md#offline-review-of-wake-evidence).

- **2026-12-27 15:10: deep sleep (M13.6) in work, `rxx` on the phone** (kernel `997b4fa80`, branch `a50-m13-sleep`). The phone enters deep sleep since `rxu`
  but does not wake (rxv, rxx: dark until a forced restart). Next: compare the wakeup masks with stock before another attempt. Everyday image: `rxj`.
  Then: 6.18.70 (prepared, not built with the new toolchain), UT daily, wired headset and Bluetooth headset calls (M15.4, not ported or tested), loose ends, M18.
- **2026-12-27 10:20: `rxj` is on the phone and is the last good image** (kernel `be6f51542`, BOOT `94c678d0b7fe7334`, DT `1fff7a2cf1b28e5a`): unused camera, ISP,
  JPEG/scaler and video blocks are switched off (G21). **Never flash rwz, rxe, rxf, rxg.** rxa, rxc, rxd, rxh and rxi are test images. One change per image from now on
  (owner, 2026-12-27). Next: battery drain with the screen off, deep sleep (`a50-m13-sleep`), 6.18.70 (`a50-6.18.70`, Rust 1.91.1.p5 is downloaded), UT daily, loose ends.
- **2026-12-27 08:45:** the phone froze in `rwz` (power domains, never flash it again) and waits in the owner's hands for Download mode. Last good image:
  **`rwy`** (scaler, MTP, Waydroid by itself; BOOT `6f76cd5246ff486b`). Next: `rxa`, blocks switched off step by step
  (`log/2026-12-27-m17.2-scaler-and-power.md`), then deep sleep (branch `a50-m13-sleep`, not compiled), then 6.18 update, then the UT daily.
- **Before that:** on `rwq` since 07:16. Waydroid: Android restarted forever, cause found (`CONFIG_CROSS_MEMORY_ATTACH` off), see `log/2026-12-27-m17.4-waydroid.md`.
  Work order of the owner: `docs/05-plan.md`, end of M17. **Camera flash works** (67 ms pulse, `log/2026-12-27-m17.3-flash-led.md`). **JPEG encoder driver works on the phone** (4 of 4 test pictures correct, 5760x4320 in 0.1 s), **photos from the Camera app are saved**, closing after a photo is fine. **The camera driver works with the real chips:** main camera revision 0x21, front and wide answer, depth not
  proven, calibration data of main, front and wide read with correct checksums, 0 kernel faults; Samsung's camera service lists 3 cameras.
  **Live view works in the Camera app.** The photo buffer fix (rwv) works, but no photo is saved: the JPEG encoder and
  scaler have no driver yet. The freeze when the camera closes is fixed (rww: five open/close cycles
  without a fault): two ISP clocks were cut while the ISP SysMMU was in use. On rwf: **Samsung's camera library starts and stops on the phone, 8 of 8 steps, 0 kernel faults.**
- **rwg panicked 0.064 s after the start, cause proven and fixed:** Linux may not access the clock gates of the camera SysMMUs. **Never flash
  rwg to rwm.** Replacements: `rwn` (for rwg, passed, BOOT `929836ef16777d92…`, DT `07cde2a3e2efcffd…`) and `rwo` (for rwh, BOOT `5cfb119994774640…`,
  DT `aa8b72ecd45db951…`) (not flashed) are built; `rwp` to `rwt` (for rwi to rwm) follow after these pass. Old images, for reference:

| Image | Adds | Kernel | BOOT | DT |
|---|---|---|---|---|
| rwf | camera library test | `21f4c06b7` | `2d4a5c822872c4b2…` | `69119797f6445519…` |
| rwg | camera clocks, SysMMUs, PHYs, I2C, supplies | `4e4bc1e17` | `05c175af0c8c1baf…` | `04a748f6f628f9aa…` |
| rwh | camera driver | `ff18a50df` | `806ff288a88f04f2…` | `2c022e4af37c0207…` |
| rwi | camera flash LED, torch current fix | `3c1b530cc` | `b55685a6c937db5d…` | `075bdbe729ad8fcb…` |
| rwj | Waydroid options | `3c1b530cc` | `8c967f3240af85e5…` | `075bdbe729ad8fcb…` |
| rwk | compressed swap, compaction | `3c1b530cc` | `eaf5e8f077a34256…` | `075bdbe729ad8fcb…` |
| rwl | everyday stock options | `3c1b530cc` | `74f3459a51f79509…` | `075bdbe729ad8fcb…` |
| rwm | file transfer over USB | `c44447086` | `b0141ce499a9a1a5…` | `075bdbe729ad8fcb…` |

- **Next action:** flash `rwr` (swap, Waydroid fixes), start Waydroid, test wide and depth cameras there, then `rws`, `rwt`. The scaler driver is
  written (`a50-m17-scaler`), emulator test running. Then G21, deep sleep, newest 6.18, newest UT daily, loose ends. Flash test images without asking.
- M17.2, M17.3 (flash), M17.4 (kernel part) and M12.13 (new) are done as far as the laptop allows. M18 has its scripts (`tools/m18/`), not run on the phone.
- Decision for the owner: `PREEMPT` and the hardware watchdog (parity row G20).
- Skills loaded and followed: all four.

## RESUME HERE (2026-12-26 15:15 — USB fixed; LDO40/audio fix rvg next)

- **Cause of the missing USB:** on some boots PMIC rail LDO37 is at 3.3 V, the DT asks for 2.8 V, `s2mpu09-acpm` may not
  write it, and the probe failed for all rails. dwc3 then waited for LDO14: no controller. Same error on 2026-12-07.
- **rvf** (BOOT `f114502b3327996a…`, kernel `69ccabcdc`): LDO37, LDO38 and LDO40 out of range and skipped, USB SSH at
  uptime 39 s, microSD detected. One boot of about 40 s.
- **rvg** (BOOT `25cb3956d919ece9…`, kernel `a61568c2d`, LDO40 writable): 5 min on 6.18, USB configured in 10 of 10
  samples and after a cable replug, sound card present, microSD, no deferred device, 0 kernel faults. All rails were in
  range on this boot, so the **LDO40 correction is not exercised yet**. Fault seen in 3 of 30 readable 6.18 logs.
- **Owner decision 2026-12-26:** "we will continue onward by being on 6.18" (stock Wi-Fi is unreliable). Stock restore
  with verification stays mandatory after a hang or failure and at the end of a session.
- **Phone:** on 6.18 `rvj` since 18:56:31 (rvi plus the sensor buffer fix); stock restore pending
  at session end. A freeze needs the buttons: there is no timer.
- **M16.3:** GNSS driver (`a50-m16-gnss` @ `7cf1ef430`), image **rvi** on the phone since 17:42:40 (BOOT
  `dfdae5825247c760…`). The GNSS chip boots, gpsd and the vendor HAL connect, 0 faults. With Location on, GNSS
  messages flow and **1-2 satellites were received (best SNR 35 dB)** in 38 min at a
  window, no position. Open: 10 min under open sky, or stock at the same window for comparison. USB-C: one plug-in gave no VBUS, cause open. `log/2026-12-26-m16.3-gnss.md`.
- **M17.1 video codec (2026-12-27):** route is mainline `s5p-mfc` (v12). **rvz** (clocks + SysMMUs) froze twice: reading
  `/sys/kernel/debug/clk/clk_summary` or a codec register on rvz hangs the phone, **do not read them there**. Fixed in **rwa** (BOOT `b631ecc95e1b3a38…`,
  kernel `a04c2595d`), on the phone since 00:16:33, starts and passes the general check; frozen once by a direct SysMMU read of my script (removed). clk_summary works: clock and SysMMU part done.
  **rwb** added the codec driver: the firmware starts. Decoding fails with error 55, because the firmware wants its buffers above its own address. **rwc** moved the firmware
  but not the buffers. **rwd** (BOOT `b1f2a107bc19dcfe…`, kernel `3aebbfd9b`), on the phone since 01:00:13, also reserves the addresses under the firmware: **decoding works**, H.264, HEVC, VP8, VP9
  identical to software, MPEG-2/4 within rounding. **Encoding works** (H.264, HEVC).
  **rwe** (BOOT `029257a91192abd0…`, kernel `12f3be5e8`) keeps the first frame for all formats and makes HEVC keep to the bit rate: on the phone since
  01:11:18, all formats pass. GStreamer's own V4L2 plugin uses the codec, tested as phablet with temporary access. **Public recipe:** `reproduce/m17-video/` (commit bc2f8d4; now `reproduce/current/`), checked from a fresh clone. User-space rest: see the owner decision below. Owner skipped the stock restore after the freezes. `log/2026-12-27-m17.1-mfc.md`
- **M17.2 camera (2026-12-27 night, laptop only, phone not touched):** Samsung's camera library runs on our 6.18 kernel in an emulator. Image **rwf** (BOOT `2d4a5c822872c4b2…`) repeats that check on the phone,
  **built, not flashed**. The vendor camera driver compiles on 6.18 (`src/m17/camera-kernel`, branch `a50-m17-camera`), never run. Next: clocks, power domains, SysMMUs, device tree. `log/2026-12-27-m17.2-camera.md`
- **Owner decision 2026-12-27: "we wont do any change other than kernel here".** M17.1 kernel part done; user-space parts moved to `docs/10-after-kernel-plan.md`. The Media Player decodes in software (Qt's choice),
  FFmpeg on the codec works with a fraction of the processor time.
- **M17.2 camera started (2026-12-27):** contract in `reference/m17-camera/contract.md`. Samsung's camera library has fixed kernel addresses; the range is unused on 6.18 by calculation. **Next:** a test image that maps
  the range and loads the library, nothing else.
- **M13.6 clock (2026-12-26):** the PMIC clock works on 6.18: first on rvx, 23:45:23 (BOOT `c689e717c44559c6…`, kernel `84ad6982c`),
  clock started by hand, read and set correctly. **On the phone since 23:54:10: rvy** (BOOT `3d38130fd1e7b234…`,
  kernel `8f28f716c`): time right from 1 s after the start, passed. No alarm yet. Memory card link for File Manager
  starts by itself. Card reads slow in phases (4-29 MB/s, also on rvu), cause open. `log/2026-12-26-m13.6-rtc.md`
- **M12.11 (new, 2026-12-26):** 6.18 cannot restart or power off: `systemctl reboot` hung until the owner used the
  buttons. Fix through `syscon-reboot`/`syscon-poweroff` in image **rvk**, on the phone since 19:31:12: **`systemctl reboot` works**,
  back in 74 s without buttons. **Power-off from the menu passed (owner)** on rvl. **No sound since that restart:** the PMIC was reset, LDO42 (rt5665) is off and not switchable;
  fix in image **rvl** (rvk + LDO42), on the phone since 19:36:26: **sound card back** on the same PMIC state.
  Sound heard by the owner. The card also
  comes up after a real power-off (PMIC reset). USB-C without VBUS after some plug-ins: **cause
  proven**, the dual-role CC chip sometimes makes the phone the source. Sink-only setting works in a trial; driver in image **rvm**, on the
  phone since 20:07:22, **passed after a power-off**. **M12.12:** negative K written unmasked to the
  MMC PLL; fixed in **rvn** (on the phone since 20:24:53), then **rvo**
  (on the phone since 20:32:06) with the microSD at 100 MHz. **microSD: long reads stall at random (M15.3 reopened), do not rely on the
  card.** **rvp** (on the phone since 20:41:33) also drops
  the first-light heartbeat: /init at **1.4 s instead of 16.4 s**. **M15.3 microSD:** the card pauses for
  over 100 ms now and then and the read was given up. rvq (200 ms, on the phone since 20:56:31) helps in part; **rvr** (600 ms, on the phone since 21:02:03): 3 x 1000 MB
  without a failed request, same sha256. Write test passed on rvu (500 MB). Removing and re-inserting the card works.
  Ubuntu Touch does not mount it because it is called mmcblk0; **On the phone since 22:33:20: rvv** (alias, mmcblk2): the card
  is mounted by Ubuntu Touch. FAT32 and exFAT were missing in the config: **On the phone since 22:43:13: rvw** adds them (FAT32 tested,
  exFAT not). The card is now one ext4 partition, MICROSD, mounted at the start. Next: the PMIC clock (RTC, M13.6).
  **On the phone since 21:14:30: rvs** (charger plug interrupt: plug and unplug seen within 0.1 s; but the interrupt ran up from the start). **On the phone since 21:23:43: rvt** (fix for that;
  interrupt quiet in two starts, one of them after a power-off). **On the phone since 21:31:19: rvu** (microSD at 200 MHz with stock's
  dividers): 3 x 1000 MB at about 80 MB/s, 0 errors, same sha256. Then the 30 s charge detection. `log/2026-12-26-m12.12-mmc-pll.md`.
  `log/2026-12-26-usb-udc-missing.md`. `log/2026-12-26-m12.11-restart-poweroff.md`.
- **M16.2 rotation cause found (2026-12-26):** all sensor IIO buffers stay off on 6.18, so no sensor event reaches user
  space. Fix in `ssp_iio.c` (`e437c61f7`), image **rvj** on the phone since 18:56:31: 21 of 23
  buffers on, sensorfwd delivers correct motion, light and orientation, 0 faults. **Rotation passed
  by the owner, both sides and back.** Automatic brightness: A50 profile from the stock tables
  (`tools/m16/repowerd/`), **passed by the owner** (covered: darker, uncovered: brighter) and
  installed permanently at 19:11. Open: proximity (rejected by sensorfwd, also on stock). See `log/2026-12-15-m16.2-sensor-hub-port.md`.
- **M16.2 owner session (rvh):** raw values of all three sensors change and the HAL list hash equals
  stock, but the owner saw no rotation, no automatic brightness, no screen-off. Session is faulty, repeat it slowly. See the M16.2 log.
- **Kernel branch** `a50-review-fixes` @ `a61568c2d` is local only (its remote is AOSP). Patches on `705a85c9d`:
  `reference/review-fixes/`. [Log](log/2026-12-26-usb-udc-missing.md).
- **Stock Wi-Fi:** the WLBT firmware panicked (0x2582) in the 01:42 boot; trigger unknown.

## Previous RESUME HERE (2026-12-26 — rvd)

- **Stock verified after rvd.** Booted 00:08:56 Dec 26 on 4.14.194.
  Owner reapplied PC mode, then USB SSH confirmed live BOOT, DTB and DTBO,
  userdata clean (8,014 files), matching amplifier calibration and 100% battery.
  The 900 s dump lacks the Linux version banner, so the image check exited 4.
  Next verify repeatability of USB on an owner-approved boot. The service
  override is temporary. [Recovery evidence](log/2026-12-25-usb-recovery.md).
- rvb plus temporary USB_MODED_ARGS=-f, BOOT 417979ecd68c66ab… and
  DT e08a83c422624d7d… on a50-review-fixes 2041268b9. Host verified USB
  SSH at 23:53:48. UDC configured at all samples from 94 through 891 s.
  Sensor collector passed. Wi-Fi SSH worked after phone-originated ping.
  [USB log](log/2026-12-25-usb-recovery.md). Outer main a55dcf0 with local
  tools, manifests and evidence, shared ACK a50-usb 4fbb731f5.
  Loaded karpathy-guidelines, caveman-compress, linux-phone-porting and
  reverse-engineer-anything.

## How to use this file (Claude Code and Codex)
Both tools work on this project. Claude Code reads `CLAUDE.md`; Codex enters through `AGENTS.md`, which defers to `CLAUDE.md`.
Read this file, then the active ticket and its log. Before trusting anything here, check `git status` in the outer repo and the
branch in `src/ack-6.18/common`. One tool at a time on the kernel checkout and on the phone. At the end of a session, update
**RESUME HERE** with commits, branch, image hashes, last test and rollback result, and the next action.

## Parity plan (2026-12-05, owner decision)
- Rule: the 6.18 kernel must be **equal or better than stock 4.14 for every feature**. Register `docs/11-parity.md`
  (17 gaps G1–G17, 9 unproven items P1–P9); new success criterion S11; plan `docs/05-plan.md` M12–M18.
- The [parity register's limitations list](docs/11-parity.md#f-accepted-limitations-and-follow-up) carries milestone
  exceptions through final validation. The [code review ledger](docs/13-code-review.md) tracks source findings.
- Remaining milestones: **M12** (M12.9 owner steps + new M12.10 Wi-Fi regression), **M13** suspend/deep idle (8 tickets),
  **M14** CPU/GPU DVFS + devfreq + thermal + Vulkan (4), **M15** device parity: Wi-Fi perf, microSD, headset/HFP,
  flashlight/hall, NFC (6), **M16** sensors + GNSS (3), **M17** MFC, camera, Waydroid (4), **M18** published image,
  S1 cold boots, full parity soak, publication (3). Index: `tasks/README.md`.

## RESUME HERE (2026-12-25 late — review fix pass done; review image rvb built, not flashed)

- **Skills loaded:** karpathy-guidelines, caveman-compress, linux-phone-porting, reverse-engineer-anything.
- **Phone:** stock 4.14 at `192.168.181.198` (restored 2026-12-17 after m16q). Not touched this session.
- **Code review:** all 33 ledger IDs + the M10 note dispositioned (`docs/13-code-review.md` "Fix pass"; log
  `log/2026-12-25-review-fix-pass.md`). Kernel fixes on **`a50-review-fixes` @ `2041268b9`** (on `a50-m16-sensors`);
  tool fixes on main. Tracked, not code: M10-R1 + M12-R3 → `tasks/M13.7`; M4-R1 `dtbs_check` unverified (no dt-schema).
- **Regression found:** WPA3/SAE compiled out in every m14–m16 build (SAE was only in the M12 builder). Parity G1
  corrected; check added to M12.10; re-enabled in rvb.
- **rvb** (`tools/review/build_rv.py rvb`): m16q config + SAE on the review branch. BOOT `d8aca4c9e36bf6bb…`,
  DT `e08a83c422624d7d…`, pinned. (`rva` was refused by the runtime guard: new `efs_addresses.sh` in the initramfs.)
- **Next:** with the owner present, `tools/m16/run_m16.sh 192.168.181.198 WIFI_IP rvb` (one variable: the review
  branch; also runs the M16.2 exact HAL-list check). Then the M16.2 owner session and close-out as below. Merge
  `a50-review-fixes` into the M16 line only after rvb passes; until then `build_m16.py` builds stop at the runtime
  guard (they now embed the fixed `efs_addresses.sh`: use the `A50_RUNTIME_LIST` opt-in as in `build_rv.py`).

## Previous RESUME HERE (2026-12-25 — M16.2: all hub sensors + grip work on 6.18 (m16q); owner checks + power open)

- **Skills loaded:** karpathy-guidelines, caveman-compress, linux-phone-porting, reverse-engineer-anything.
- **Phone:** stock 4.14 at `192.168.181.198`, restored 2026-12-17 16:56:05 after m16q (pre-flight, fsck clean,
  calibration match). No test running.
- **Branch `a50-m16-sensors` @ `705a85c9d`** (worktree `src/m14/gpu-ondemand-kernel`). m16q = BOOT `0f4dfeef…`
  (= m16p), DT `8cc1d04e…`. Log `log/2026-12-15-m16.2-sensor-hub-port.md`.
- **Done in M16.2:** hub firmware runs; ICM42605M, AK09918C, TCS3701, STK3031 detected (= stock); 23 IIO devices
  incl. `pocket_mode_sensor` (stock 24: + CMGP ADC, outside the hub); grip TC3XXK probes, fw 0x3123 (= stock);
  0 hub errors, 0 faults. Fixes: gpm8/9 hub pinctrl (`fad1303c5`), CMGP I2C/USI01 on the RCO (`9f3046791`), stock
  type numbering (`57f0eb9c8`), grip bus pin states (`705a85c9d`).
- **HAL list:** stock `sensor_spec` 968 B (= `SensorList size 968 num 22`), printable text equal to 6.18's; exact hash
  check (`M16_SPECSHA`, `M16_HALLIST`) added to the collector, runs on the next 6.18 boot.
- **Remaining M16.2:** owner session `tools/m16/owner_checks.sh` on stock, then on 6.18 (rotation, light, proximity,
  4 min screen-off hub IRQ/wakeups/current); exact HAL-list check; close-out (ticket, `tasks/README.md`, parity G9).
  Parity item: `grip_firm_version_phone` 0x0000 (driver's built-in fw copy absent; no functional effect).
- **Code review (Codex ledger `docs/13-code-review.md`):** re-checked 2026-12-25 — all 8 High findings still present
  (M2-R1, M3-R1, M3-R4, M5-R1, M8-R1, M11-R1, M12-R1, M12-R2).

## Previous RESUME HERE (2026-12-17 16:15 — M16.2: all four hub sensors detected on 6.18 (m16o); m16p built)

- **Skills loaded:** karpathy-guidelines, caveman-compress, linux-phone-porting, reverse-engineer-anything.
- **Phone:** stock 4.14 at `192.168.181.198`, restored 16:04:28 after m16o; pre-flight, fsck clean, calibration match.
- **Branch `a50-m16-sensors` @ `57f0eb9c8`.** Evidence channel: the CHUB firmware log (`flush_log` -> debugfs
  `nanohub/fw`, collector `M16_HUBLOG`; stock reference `reference/m16/stock-chub-fw-log.txt`).
- **Cause of the missing magnetometer/proximity** (two stock side effects): gpm8/gpm9 (hub's USI_CMGP02 I2C) muxed by
  stock's AP NFC I2C node -> now the contexthub's own pinctrl (`fad1303c5`, m16n); CMGP I2C/USI01 muxes on the RCO
  by stock `exynos9610_vclk_init` -> `assigned-clock-parents` with new `CLK_OSCCLK_RCO_CMGP` (`9f3046791`, m16o).
- **m16o:** hub lists ICM42605M, AK09918C, TCS3701, STK3031 (= stock); prox 320/318 (stock 293); mag `-1,-1,-1`
  (= stock); accel live; light 0s (= stock); hub log clean; 22 IIO devices (stock 24: + CMGP ADC, + pocket_mode_sensor);
  TFA amp active; 0 faults.
- **m16p built, untested** (`57f0eb9c8`): stock sensor type numbering (`SSP_SENSOR_TYPES_A11`, stock Mint kernel had
  MINT_PLATFORM_VERSION <= 11) -> expect `pocket_mode_sensor`, 23 IIO. Boot `0f4dfeef…`, DT same as m16o.
- **Remaining M16.2:** run m16p; grip (tc3xxk pinctrl -19, Codex note); owner checks (rotation, light, proximity in a
  call; stock sensorfwd has no proximity adaptor either); screen-off power vs stock; close-out (ticket, parity G9).
  Out of M16.2: CMGP ADC (`11c30000.adc`, `EXYNOS_ADC` off). M16.3 GNSS not started.

## Previous RESUME HERE (2026-12-17 14:43 — M16.2: mag/prox still missing; 4 hypotheses tested/refuted today)

- **Skills loaded:** karpathy-guidelines, caveman-compress, linux-phone-porting, reverse-engineer-anything.
- **Phone:** stock 4.14.194 at `192.168.181.198` (office Wi-Fi; ssh `HostKeyAlias=192.168.0.171`), restored 14:35:54
  (pre-flight, fsck clean, calibration match), then a plain stock reboot at 14:39:35 (trying to read the stock [SSP]
  log) — up and reachable, stock.
- **Branch `a50-m16-sensors` @ `28aad5a0a`**.
- **Tested and refuted for AK09918C (mag) + STK3031 (prox):** chub bus rate fixed to 104005632 Hz (m16k); full reset path
  with TZPC/BAAW/reload (m16l); SHUB bus user mux 0x11000100 = CLKCMU_SHUB_BUS (m16m, `28aad5a0a`); regulator states are
  at parity with stock (same rails disabled/enabled); CMGP USI modes (m16j); kernel SENSORS_SSP* config, DT ssp-*
  properties (stock DTBO fragment@47 == our DT), sensor LDO GPIO (gpm21-0 out hi). In all tests accel/gyro/light work,
  connect bitmap is `0x7c824f0032` (bits 1/4/5 set; 2 mag + 8 prox clear), 0 faults.
- **Next ideas:** (1) disassemble the hub firmware further to find the I2C bus base/address/GPIO of the AK09918C and
  STK3031 drivers (`i2cDrvMaster` code near 0x11500; descriptor names at 0x1f309 / 0x19c41; wrapped as ELF
  /tmp/fw2.o -> /tmp/fw2.dis); (2) compare the SHUB QCH register initial values (0x11003018 CM4, 0x301c GPIO, 0x3020
  I2C_SHUB00, 0x3050 USI_SHUB00) and the SHUB CMU dividers (0x11001000/0x11001800/0x1100201c/0x11002044) against the
  vendor cal framework; (3) fix the grip `tc3xxk` i2c pinctrl (-19).
- **Remaining M16.2 after mag/prox:** grip, owner checks (rotation, light, proximity in a call — stock UT sensorfwd has
  no proximityadaptor either), screen-off power, close-out (ticket, parity G9). M16.3 GNSS not started.

## Previous RESUME HERE (2026-12-15 16:31 — M16.2 sensor hub ported; driver probes, data blocked on poweron/firmware)

- **Skills loaded:** karpathy-guidelines, caveman-compress, linux-phone-porting, reverse-engineer-anything.
- **M16.2 in progress** (branch `a50-m16-sensors` @ `e6fad68fe`, images m16a..m16d, log
  `log/2026-12-15-m16.2-sensor-hub-port.md`, evidence `reference/m16/m16d-sensors.txt`):
  - Ported `drivers/staging/nanohub` + `drivers/sensorhub` (+ `drivers/soc/samsung/cal-if/pmucal_shub.c`,
    `drivers/soc/samsung/exynos-smc.c`, `linux/wakelock.h`, `linux/smc.h`) and the `contexthub` DT node (root) with
    A50 props; `chub@fd000000` `exynos,chub_rmem` (no-map removed), PMU/QCH regs via `devm_ioremap`.
  - m16d: probe succeeds -> `/dev/ssp_sensorhub`, `/dev/batch_io`, `/dev/ssp_data_injection`,
    `/sys/class/sensors/{accelerometer,gyro,light,magnetic,proximity}_sensor` + `ssp_sensor`, `mcu_name=CHUB_EXYNOS9610`,
    0 faults.
  - **Blocker:** at ~39 s the HAL writes the `poweron` attr -> `contexthub_download_image(BL)` fails on
    `sensorhub/shub_bl.fw` (-2, file absent everywhere and in the stock images) -> `poweron failed -2`; `raw_data` empty.
    Next: check whether the hub is already alive from the bootloader (skip/alt poweron), whether IRQ 39 fires
    (`/proc/interrupts`), and that `ssp_platform_start_refrsh_task()` runs.
- **M16.3 GNSS not started** (port `drivers/misc/gnss_if` -> `/dev/gnss_ipc`; outdoor fix test needs outdoors).
- **Phone:** stock 4.14.194 restored 2026-12-15 16:29:43 (fsck clean, calibration matches) at 192.168.180.130.

## Previous RESUME HERE (2026-12-13 12:53 — m143d CPU DVFS fixed, GPU performance open)

- **Phone:** stock 4.14.194 at `192.168.1.152`, booted 12:52:35. All three
  partition hashes, userdata fsck (7,655 files) and calibration passed at
  12:53:05. Complete m143d 900 s dump with no fatal kernel, ACPM rate, or
  GPU/SysMMU fault signature. No phone test or build active. The owner asked
  to stop after this cycle. [Verification](reference/m14-dvfs/m143d-rollback.txt).
- **CPU:** m143c removed the FVMap diagnostic SRAM scan and still reproduced
  the clock lock. `3d9d14a15` had encoded kHz as Hz in CPU `opp-hz`.
  m143d reuses m143c BOOT `db7725637555970f…` with DT `2fe269187bfbb958…`.
  The corrected 28 stock rates and Energy Model entries passed, with real
  hardware frequency changes early and after 600 s. In short SHA-256 tests
  CPU throughput was +4.4% single A73 and +6.7% for the A53/A73 pair.
  Sustained thermal parity is still open. Corrected DT source is clean on
  `a50-m14-cpu-opp-hz/e77d1fcc7` in `src/m14/cpu-opp-hz-kernel`.
  [m143d inputs](reference/m13-power/m143d-inputs.json).
- **Graphics:** m143d and stock matched Vulkan 1.1.131, all 57 device
  extensions and offscreen readback. Stock GLES gave 375 fps versus 105 fps
  automatic and 212 fps with a reported 1053 MHz GPU minimum on m143d.
  The original 260 MHz floor was restored. MIF/INT/DISP/CAM/AUD QoS/devfreq,
  sustained thermal and graphics parity, UI/Vulkan presentation, S3–S9,
  and the final publication remain open. [Results](reference/m14-dvfs/m143d-benchmarks.txt).
- **Next:** m143e at BOOT `6aa89d93dce5d8ef…`, same DT, config and initramfs
  as m143d. Source `a50-m14-g3d-counter/8828a5670` in `src/m14/g3d-counter-kernel`.
  It is built and unflashed. Use the kbase cycle-counter reader to verify
  hardware G3D rates before tuning the governor or implementing bus votes.
  Shared ACK remains clean on `a50-usb/4fbb731f5`. The outer repo is at
  `2bba0da` with uncommitted test results, OPP fix and diagnostic patches.
  [Session log](log/2026-12-13-m14.4-cpu-opp-unit-fix.md) ·
  [m143e inputs](reference/m13-power/m143e-inputs.json).

## Previous RESUME HERE (2026-12-13 04:06 — M14.4 CPU rate bisect, stock restored)

- **Phone:** stock 4.14.194 at `192.168.1.152`, booted 04:05:36. The stock chain verified
  BOOT/DTB/DTBO, clean userdata fsck (7,653 files), and matching amplifier calibration
  at 04:06:14. The complete m142h 900 s dump has no fatal-kernel or ACPM channel-0
  error signature. The first wrapper exited after the measurement because it was edited
  while running. The kernel timer still reached Download mode and the recovery runner
  completed the restore. No test or build remains active. The owner asked to stop here.
  [Verification](reference/m14-dvfs/m142h-pmu-rollback.txt).
- **M14.2:** closed on its tested images. CPU scaling, stock-derived cooling and the FVMap
  Energy Model passed. M14.4 tracks the later-build CPU rate regression. **M14.3** has
  G3D devfreq and reported OPP transitions on m143b; sustained GPU load comparison and
  MIF/INT/DISP/CAM/AUD QoS/devfreq are open. Stock Exynos9610's bus governor consumes QoS votes.
  [M14.3](tasks/M14.3-gpu-dvfs-devfreq.md).
- **M14.4:** m142e and m142h both applied explicit requests at boot and after 600 s, as
  verified by PMU. The previously observed m143b CPU clock lock is still open. Both stock and
  m142e passed Mali-G72 Vulkan 1.1.131 offscreen readback with identical versions for 57
  extensions. The in-RAM graphics probes avoid installing packages. The final-kernel graphics
  and performance comparisons, on-screen presentation, S3–S9 and publication remain open.
  [Session log](log/2026-12-13-m14.4-dvfs-bisect-and-graphics.md).
- **Next:** boot `m143c` and check both CPU clocks by PMU early and after 600 s, then
  compare CPU and GLES performance to stock. The candidate removes only the test-only
  FVMap scan from ACPM probe. Config, DTB and initramfs match m143b. Candidate BOOT
  `db7725637555970f…`, DTB `5fcc0ae8df7fe0f7…`. Candidate source is clean on
  `a50-m14-no-fvmap-dump/6a188b925` in `src/m14/no-fvmap-dump-kernel`. The original
  worktree is clean on `a50-m14-em/3978de3ca`; shared ACK is clean on `a50-usb/4fbb731f5`.
  The outer repository carries the bisect evidence, graphics probes and m143c kernel patch.
  [Pinned inputs](reference/m13-power/m143c-inputs.json).

## Previous RESUME HERE (2026-12-12 — M14.2 physical cooling evidence complete; EM/IPA decision open)
- **M14.2 done so far:** cpufreq on ACPM DVFS (FVP plugin loaded+attached as stock), `schedutil`, all stock levels on both
  clusters (m142g, 38 steps), emulated cooling caps applied/released (m142j, step_wise fixed-state fix `209fb6483`),
  replay under real load reached both maxima and both minima (m142k).
- **m142l (2026-12-12, slow ramp + ftrace, same m142j image):** the **A73 cap was captured physically** - at 80.9 C the
  PASSIVE trip fires, `cdev_update cpufreq-cpu4 target=3`, `cpu_frequency 2080000` on all four A73 CPUs within 0.4 ms;
  release at 75.8 C back to 2314 MHz. Traces: reference/m14-dvfs/m142l-trace-filtered.txt.gz.
- **New finding: the BIG loop flaps at 1 Hz** - the TMU samples at 1.024 s and the big zone alternates 80.9/75.8 C, so the
  DT 4 C hysteresis is smaller than the sample step. Stock's BIG zone uses `power_allocator` (not trip-driven).
- **LITTLE caps are emulation-only:** four A53 cores at 100 % for 90 s stabilised at 54 C (peak 55), ~27 C below its first
  cap; the zones are effectively independent. Evidence reference/m14-dvfs/m142m-little-sustained.txt.
- **Transport note:** the 6.18 USB gadget did not enumerate on the m142l boot; the collector and traces were driven and
  read over **Wi-Fi** (192.168.1.228), and download mode + rollback still worked. Wi-Fi SSH is a valid fallback channel.
- **Next M14.2:** (1) decide the BIG control loop (accept the flap with the stock 76 C release, widen hysteresis, or move
  BIG to `power_allocator` as stock - the latter needs the EM first); (2) translate the stock energy data
  (`capacity-mips` 230/480, `power-coefficient` 450/870 in `exynos9610.dts`) into a mainline EM/CPU-cooling configuration;
  (3) verify the ACPM FVP MIF notification path (channel 5, async); (4) closing items: 900 s dump clean (done), M13 idle
  counters unaffected, stock restore verified (done each run).
- **Phone:** stock 4.14.194 restored 2026-12-12 00:26:46, battery 84 % charging, reachable at **192.168.1.151** (Wi-Fi
  power-saves; broadcast ping wakes it). 6.18 boots are reachable over Wi-Fi too (e.g. 192.168.1.228) - use that when the
  USB gadget does not enumerate.

## Previous RESUME HERE (2026-12-10 01:04 — M14.2 cooling emulation passed)
- **Phone:** stock 4.14.194 restored after `m142j`, reachable at `192.168.1.151`.
  At 01:04:41, pre-flight passed, all three partitions matched, fsck was clean (7,559 files),
  and calibration matched. `CHAIN_STOCK_OK` in `src/m13/chain-stock-20261210-010335/run.txt`.
  No test or restore is active. The owner asked to stop after this cycle.
- **Kernel:** `src/m14/cpufreq-kernel` on clean `a50-m14-cpu-cooling-release/209fb6483`.
  The cooling maps are on `a50-m14-cpu-cooling/beffb002e`. The tested schedutil base
  remains at `a50-m14-cpufreq/a260bedf5`. The ACPM test gate
  is removed, clock publication requires FVP attached, and `schedutil` is default. Shared
  ACK tree was clean on `a50-usb`. Outer work started at `751906c`.
- **Test:** `m142h` BOOT `d6608cd856dd89c2…`, DT `93e83fd88e176d63…`. Both policies registered
  with `schedutil`; A53 reached 1742 MHz. A73 hit the 63°C test cutoff (64.661°C observed)
  before its peak could be recorded. The retry `m142h2` used the same image and a two-second A73
  pulse but reached 63.644°C at the cutoff. The A73 peak and both idle minimums remain unverified.
  No ACPM rate errors in either collected log. [Ticket and evidence](tasks/M14.2-cpufreq-thermal.md#m142h-result).
- **Cooling:** stock ECT shows BIG 2080 MHz at the 80°C limit with release at 76°C, and LITTLE
  caps 1326/1053/702/403 MHz at 81/91/96/101°C. `m142i` exposed a stale 1053 MHz cap after clearing
  emulation. The fixed-state release change in `m142j` passed all five caps and releases with
  emulated temperatures and no workload. BOOT `2ef5aed1a46bbb89…`, DT `f22b91c182c5ac23…`.
  [Session log](log/2026-12-10-m14.2-schedutil.md).
- **Remaining:** A73 automatic maximum, post-load idle minimum on both policies, physical thermal
  throttling and 900 s soak, stock energy model, and FVP channel-5 MIF notifications.

## Previous RESUME HERE (2026-12-09 11:39 — M14.2: all CPU levels work; stock restored)
- **Phone:** stock 4.14 restored and verified (`CHAIN_STOCK_OK` 11:38:20, pre-flight, fsck clean 7555 files,
  calibration). No test or flash active.
- **M14.2:** kernel `a50-m14-cpufreq` (worktree `src/m14/cpufreq-kernel`, head `f506fe6fa`): ACPM DVFS + clk-acpm (9610)
  + cpufreq-dt (stock OPPs) + PMU nodes + ACPM FVP plugin load/attach + byte-length fix; TEST ONLY `armed_mask` gate and
  ACPM table logging; default governor `userspace`. `m142g`: all 28 stock levels (A53 403–1742, A73 936–2314 MHz), 38
  steps, every one within 1.34 % (cycle counter), no ACPM errors. [Ticket](tasks/M14.2-cpufreq-thermal.md).
- **Next (proposed):** `m142h` = gate removed, default governor `schedutil`; test load → max and idle → min on both
  clusters. Then thermal (cpufreq cooling; ACPM TMU plugin question) and the FVP MIF notifications (ch5).
- M13.5 interim shipped; M13.6/G2 open; M13.7/M13.8 blocked on M13.6.

## Previous RESUME HERE (2026-12-08 — M13.5 deep-idle interim)
- **Phone:** stock 4.14 restored after `m135i` and verified (`CHAIN_STOCK_OK` 02:44:35, pre-flight, fsck clean,
  calibration). `m135i` soak passed: C2/C3 active, CPUs 0-7, 0 failed units, no fault (the `faults=1` is the
  `oops=panic` boot argument). [Interim log](log/2026-12-08-m13.5-interim.md#m135i-validation-result).
- **Owner decision:** proceed with the M13.5 interim profile. M13.6/G2 stays open after the
  consolidated `m13s17` early return. M13.7 and M13.8 still depend on verified system resume.
- **Kernel:** `src/m12/idle-interim-kernel` on `a50-m13-idle-interim/219427bb7`. It integrates
  C2 on all eight cores and the A73 C3 path. The runtime C3 switch and the PMU write test
  are removed. Both automatic suspend masks remain. The previously tested C3 drain result
  is ~90 mA awake with the screen off, against ~72 mA on stock. That gap stays open.
- **Validation:** `m135i` BOOT `73a82f4eb8898183…`, DT `78fcfcb482002c3f…`.
  Config, DTB and I10 cpio match `m13c3a`. The owner approved one validation boot and
  stock restore. [Pinned inputs](reference/m13-power/m135i-inputs.json).
- **Release source:** [M13.5 interim profile](reproduce/m13-idle/README.md) with 131 locked
  patches, config and I10 initramfs. A fresh cached checkout reproduced the locked kernel
  tree, DTB and cpio and passed the UFS and sense tests. The clean BOOT is `1f2643d8afed00bd…`.
  It uses the same kernel source as `m135i` and disables the timed diagnostic reset.
  [Public build record](reference/m13-power/m135-idle-public-build.json).

## Previous RESUME HERE (2026-12-08 01:00 — M13.6 stock reference captured and m13s17 tested)
- **Phone:** stock 4.14.194 booted at 01:00:11 and was verified on Wi-Fi at `192.168.1.151`.
  BOOT, DTB and DTBO match baseline. Userdata fsck was clean (7,542 files), calibration matched,
  and the chain reported `CHAIN_STOCK_OK` at 01:00:48. No phone test is running.
- **Stock reference:** the logging-only stock image (`0d6f9f949c07fb57…`) recorded 14.714 s of
  normal SYS_SLEEP with USB unplugged. The MIF-down counter increased from 0 to 29. Stock resumed
  before the Power prompt, with the WLBT mailbox flag set and no EINT shown. A Power-key wake and a
  full minute of stock sleep remain unverified. [Log](log/2026-12-07-m13.6-deep-suspend.md#2026-12-08-stock-reference-14714-seconds-of-real-sys_sleep).
- **Candidate:** `m13s17`, BOOT `829097949bf439da…`, `src/m12/suspend-kernel` on clean
  `a50-m13-stock-lpm-test/f5be4ed93`. Build and host tests passed. Resolved config, DTB, DT image
  (`78fcfcb482002c3f…`) and initramfs match `m13s16` byte-for-byte.
  The comparison of 245 offsets found 52 differences vs `m13s16`. The patch applies the stock-verified
  masked initialization at 46 offsets, including top/memory power and oscillator settings. The remaining
  six differences are wake masks, status and CPU-offline-order effects. Shared `src/ack-6.18/common` stays
  on clean `a50-usb`. Outer `main` started at `630c6f9`; this session's outer changes are uncommitted.
- **`m13s17` result:** booted with the added PMU options and attempted unplugged SYS_SLEEP with stock
  internal wake masks. The PSCI call and return share a timestamp, Linux reported `-95`, and wake status
  was zero. The user saw the screen light up on USB reconnection. The capture shows the sleep request
  had already returned. The stock comparison fell from 52 differences to six. `CONNECT_SLEEP_STATUS`
  remains `0x00020000` on stock vs `0x00000001` on the port. The three CPU register differences track
  offline order or status. The remaining two are the external wake mask and one PPC bit.
  [Entry comparison](reference/m13-power/m13slp-stock-sustained-vs-s17.tsv).
- **Decision pending:** the consolidated test did not enter sustained sleep. Power/RTC/charger wake and ten
  cycles remain open. Under the agreed timebox, the owner decides whether to ship M13.5 deep idle as an
  interim state and keep M13.6/G2 open. No further 6.18 sleep boot is planned in this cycle.

## Previous RESUME HERE (2026-12-08 00:31 — M13.6 course correction)
- **Phone:** stock 4.14 restored and verified at 00:30 (`CHAIN_STOCK_OK`, pre-flight, fsck clean 7540 files,
  calibration). No test or flash active.
- **Kernel:** worktree `src/m12/suspend-kernel`, branch `a50-m13-alive-eint-filter` head `e249f3caa` (m13s16: ALIVE
  filter switching, optional `wdt_through_sleep` (off), PSCI return code logged).
- **M13.6 state:** the firmware SYS_SLEEP call either returns at once (PSCI_SUCCESS without power-down, -95; with a
  pending WLBT wake in m13s10/s11, with nothing latched in m13s15/s16 — not caused by the watchdog) or never returns
  (m13s12, m13s14; Power gives no reaction). Asleep-with-broken-wake vs hung-in-entry is still unknown.
- **Course correction (owner, 2026-12-08):** no more 6.18 sleep-test boots until a real stock sleep is captured.
  Next action: one stock-kernel boot with `tools/m13/stock-sleep/run-dump-test.sh` where stock really sleeps (~1 min,
  owner wakes with Power), then an offline diff of entry state vs the 6.18 dump, then one 6.18 build with all
  differences. Timebox: if that fails, ship M13.5 deep idle as interim, keep G2 open, move on (owner decision).
  Details: [M13.6 log](log/2026-12-07-m13.6-deep-suspend.md) "Course correction".
- **Chain mode:** `tools/m13/chain.sh test TAG IP` / `chain.sh stock IP`; each flash needs the owner's go. The
  sysrq → Download step can stall (m13s16); then the owner forces Download mode.

## Previous RESUME HERE (2026-12-07 — M13.6 firmware sleep entry comparison)

- **Latest M13.6 state:** `m13s7` passed processor and full syscore dry runs, including A73 cluster
  offline/online, stock save/restore and early-wakeup sequences. Real `SYS_SLEEP` did not resume
  even with USB unplugged. The USB CMU bus-clock reference and the CPU_PM system-sleep exception
  fixed the earlier dry-run blockers. [M13.6 log](log/2026-12-07-m13.6-deep-suspend.md).
- **Stock reference:** BOOT `0d6f9f94…` captured 245 PMU offsets at entry and return and all seven
  secondary CPU_OFF values in normal `SYS_SLEEP`. The firmware returned after 17 ms of suspended
  timekeeping, and stock reported no memory-interface power-down. The baseline BOOT, DTB and DTBO
  were verified after rollback, and stock fsck was clean (7,497 files). Stock booted at 03:03:38 on
  `192.168.1.151`. [Stock PMU evidence](reference/m13-power/m13slp-stock-pmu.txt).
- **6.18 comparison:** `m13s8` on `a50-m13-suspend-test/2b4bd55f2`, BOOT `b5561358…`, DT `78fcfcb4…`.
  Processor and core tests passed, with all CPUs back, zero failed units and zero reported faults.
  It requested cluster power-down for all seven CPU_OFF calls because the dying CPU's topology
  masks had already been removed. Stock requested it only for the final A73 core. 57 of 245 PMU
  values differ, including four stock central-sequencer initialization bits. [Comparison](reference/m13-power/m13s8-stock-pmu-diff.tsv).
- **Verified CPU_OFF fix:** `m13s9` on `src/m12/suspend-kernel`, `a50-m13-cpu-off-affinity/192614324`,
  BOOT `379ded3d29a81a1a…`, unchanged DT/config/cpio. Both dry runs passed. Only CPU4 requested
  cluster power-down, as expected with the port's reverse offline order. All CPUs returned and
  systemd was running with zero failed units. Outer start `059d092`, originally clean and tracking
  `origin/main`. [Comparison after fix](reference/m13-power/m13s9-stock-pmu-diff.tsv).
- **Last verified phone state:** stock 4.14.194 booted at 03:28:48 on `192.168.1.151`. BOOT, DTB and
  DTBO matched. Userdata fsck was clean (7,524 files), and amplifier calibration matched. The user
  asked to stop here. The outer repo carries the CPU_OFF patch and focused comparison evidence.
- **Next:** investigate the four stock central SoC/MIF sequencer init bits at `0x8204`, `0x8210`,
  `0x8224` and `0x8230`. They are still missing after the CPU_OFF fix. Treat the ACPM state as a
  separate hypothesis. Actual firmware sleep and RTC alarm wake still need verification.
- **M13 status:** stock idle, wake-source and drain measurements recorded (M13.1), s2idle route
  dropped after its lockup and PMU binding verified (M13.2), inert CPU PM boot passed with patch
  and DT validation pending (M13.3), ADR-0015 accepted (M13.4). C2 and A73 C3 work in diagnostics,
  with C3 integration and the ~18 mA awake screen-off drain gap still open (M13.5). RTC alarm,
  firmware sleep resume and ten cycles remain open (M13.6), followed by device and call/SMS wake
  (M13.7) and automatic suspend, drain and final regression (M13.8).

## Previous RESUME HERE (2026-12-06 — C2-enabled platform dry run passes)
- **Latest M13.6 test:** `m13ufse` in `src/m12/ufs-trace-kernel` on clean `a50-m13-c2-pm-guard/c67470355`.
  BOOT `af58052132049587…`, DT `78fcfcb482002c3f…`. The only source change from `m13ufsd` vetoes
  per-core PSCI idle while `sys_insuspend` suppresses the required PMU preparation. The same C2-on
  platform test completed thaw, audio cleanup and the 300 s dump. Systemd running, zero failed
  units, userdata read-write. This validates the callback dry run. Deep `mem` and wake remain open.
  [Follow-up runs](log/2026-12-06-m13.6-c2-on-dry-run.md#follow-up-controls).
- **Earlier M13.6 test:** `m13ufsd` on `a50-m13-ufs-c2-restore/116910748`.
  BOOT `22167017100c80fb…`, DT `78fcfcb482002c3f…`. The only source change from `m13ufsc` is the per-CPU
  CPU_PM entry/restore patch. With C2 enabled, the dry run reached `thaw_processes()` and CPU0 waited for
  an SMP rendezvous. The watchdog flagged CPU1, and panic stop received no response from CPUs 1–7.
  `PM: suspend exit` was absent. Disabling C2 only on CPUs 0–3 also failed during thaw, with CPU5
  flagged and CPUs 5–7 unresponsive. [Test evidence](log/2026-12-06-m13.6-c2-on-dry-run.md#cpu-pm-restore-candidate).
- **M13.6 controls:** `m13ufsc` at `a50-m13-ufs-trace/eba2a7abf`.
  BOOT `d00acdd04f88e2c1…`, DT `78fcfcb482002c3f…`. The prior C2-off run completed suspend and resume
  callbacks. The identical image with C2 left enabled completed suspend/noirq and began resume. Mali
  reset and UFS Hibern8 exit timed out, followed by a CPU4 hard lockup. The earlier UFS clock-release
  lockup and FSYS pinctrl exception were absent. This was a `pm_test=platform` dry run.
- **RTC progress:** `m13rtcu` from `a50-m13-rtc-update-test/6e6cd8055` timed out on UPDATE (`0x02`).
  The BOOT-only stock trace confirmed an advancing RTC and captured latch and bulk-read TX messages.
  `m13rtcv` at `src/m12/rtc-kernel` on clean `a50-m13-rtc-bulk-test/4f0ddd611` also timed out.
  BOOT `029ae64f55ed1f9e…`, same DT/config/cpio as `m13rtcu`. Its SRAM snapshot confirms the stock
  bulk-read payload was queued and remained unconsumed. The previous boot-time type-1 read completed.
- **Next M13.6 action:** measure a runtime type-1 regulator read immediately before the first RTC request
  and snapshot the queue. This distinguishes an already-stalled ACPM channel from a stall that starts
  with RTC traffic. RTC alarm proof and deep `mem` remain open.
  [Stock comparison and 6.18 evidence](log/2026-12-06-m13.6-c2-on-dry-run.md#stock-rtc-comparison-setup).
- **Working tree:** outer HEAD `e4e2d1f`, with uncommitted M13 docs, evidence and tools.
  Shared `src/ack-6.18/common` remains clean on `a50-usb`.
- **C3 diagnostic `m13c3a`:** outer start `e4e2d1f`; `src/m12/c3-kernel` on
  `a50-m13-c3-test/4a6bb3837`. BOOT `d58809fdfb0e4a15…`, DT `78fcfcb482002c3f…`;
  resolved config, DTB and embedded cpio equal `m13n`. Four-minute opt-in trial completed with
  64,424 successful and 26,157 rejected requests, systemd running, userdata read-write, USB configured.
  Direct PMU samples observed the A73 sequencer off only with C3 enabled. C3 was then disabled.
  The 900 s dump completed (969,015 B, no fault signature). Stock came back at 21:12:49,
  partition hashes verified and fsck clean (7,425 files). [C3 log](log/2026-12-05-m13.5-c3a.md).
- **RTC diagnostics:** stock uses S2MPU09 alarm0 on GPA2.0. The SoC RTC at `11a20000` is unbound on stock.
  Test BOOT `28191be2bc8c36ce…` with the unchanged `m13n` DT/config/ramdisk. The test branch
  `src/m12/rtc-kernel` on `a50-m13-rtc-test`, tested commit `417915211`. The first RTC control read stalled
  ACPM channel 2 before the latch or alarm writes. The retry `58bbd170b` matched the stock read payload and
  stopped at the same request. Both timed dumps and stock post-flights passed. RTC wake remains open.
- **Wake diagnostic `m13wakeq`:** `src/m12/wake-mask-kernel` on `a50-m13-wake-mask-test/68075dcad`.
  BOOT `320760bb5835d4fe…`, same DTB and embedded cpio. Adds the 9610 ALIVE wake mask at `0x650` and
  PM debug for the device/noirq dry run. ABOX first vetoed suspend with PulseAudio active. After temporary audio
  quiesce, CPU7 locked up during device suspend. The same image repeated the CPU7 lockup with all eight C2
  states disabled. The traced repeat found one unmatched suspend callback, `exynos-ufshc 13520000.ufs` on CPU7.
  The UFS device WLUN returned 0 just before it. The `m13ufsa` checkpoint run on
  `a50-m13-ufs-trace/945216421` reproduced the lockup inside the CCF release of `sclk_unipro_main`.
  IRQ disable and `core_clk` release completed. The VS HCI completion hook was never reached.
  The clock trace showed the TOP FSYS bus disable complete before the UniPro leaf disable stalled.
  `m13ufsb` at `b84f61efe` holds the existing FSYS register-bus clock and passed the UFS callback.
  The ALIVE pinctrl programmed `0xffff7fff`, then the FSYS pinctrl at `13490000` panicked in late suspend.
  Candidate `m13ufsc` at `eba2a7abf` restores the stock FSYS GPIO IRQ initializer.
- **Latest:** deep idle **works on the mainline route** (no Samsung PM stack): `m13m` = upstream `cpuidle-psci` with
  stock's C2 values marked `local-timer-stop`, a small 9610 hook in mainline `exynos-pmu` (per-core power on/off, stock
  boot-time PMU settings, big-cluster wake-up steps), the MCT as always-on timer, and `NO_HZ_IDLE`. Result: C2 residency
  per core 93-96 % (cores 1-3) and 93-95 % (cores 4-7) against stock 92-100 %; menu governor as stock; 0 faults; clean
  900 s-class dump; stock restored and verified. Outer `main` = `ebc7879`, kernel `a50-m124-bat-test` = `1218e97c8`.
- **Diagnostic 900 s (`m13n`, same kernel/DT, only `CONFIG_A50_DIAG_DUMP_AFTER=900`):** cores 1-7 sit at **77-95 % c2**
  with 60-214 entries/s, 2-25 rejections/s and **28-56 interrupts/s**; cpu0 is dominated by the collector itself
  (1032 entries/s, 744 rejections/s, 51.5 % c2) and must be excluded. The earlier "A73 85-95 wakes/s" was not
  reproduced. Evidence `log/2026-12-05-m13.5-diagnostic-900s.md`, `src/m12/m13n-raw/`.
- **Next in M13.5:** integrate the tested A73 cluster sequence and compare quiet screen-off residency/current
  with stock. Stock lists `cpd_cl1` and `sicd`; the `cpd_cl0` node has no entry-allowed CPUs.
- **M12 status:** M12.1-M12.6 done (M12.4/M12.6 with documented limits); M12.7 parked into M13; **M12.9** incomplete only
  on the owner-interactive parts (S7 call with voice + SMS, S8 A2DP, app open/close memory cycle) - non-interactive part
  passed (`log/2026-12-05-m12.9-regression-partial.md`); **M12.10 (Wi-Fi)** root-caused and fixed in-tree: the port had
  dropped `CONFIG_SCSC_WLAN_SAE_CONFIG`/`SAE_PWE` (now enabled; `slsi_synchronised_response` compiled in, images
  `boot-m1210c.img` 1d7fc9b8…). Remaining Wi-Fi work is phone-side profile hygiene (duplicate profiles for two SSIDs,
  several bound to the old `swlan0`; the SAE profile's key is agent-owned), then one autoconnect boot for the S4 evidence.
- **Last verified stock connection:** `4.14.194`, booted 2026-12-06 17:50:00, reachable at **192.168.1.151**.
  BOOT, DTB and DTBO matched stock and fsck was clean (7,435 files). The existing trusted
  SSH key was verified using `HostKeyAlias=192.168.0.171` and strict host key checking.
- **Handy commands:** flash a test = `tools/m12/run_m13n.sh BASELINE_WIFI_IP` style runners (pre-flight, heimdall, detached
  collector, timed dump, auto stock restore; collector persists to `/var/log/m13/` on the phone). Builds:
  `python3 -I tools/m12/build_<tag>.py <tag>` (needs `src/m11/shim/bc`, clang `clang-r584948c`).
- **M13.4 done:** the owner accepted [ADR-0015](docs/decisions/ADR-0015-exynos9610-idle-and-suspend-route.md).
  Open: C3 integration and comparable screen-off data, the PMIC alarm and wake mask, deep suspend and resume.

## Previous RESUME HERE (2026-11-30 late, M11 CLOSED)
- **M11 closed 2026-11-30** (owner: "do fault-injection boot and close 11.4 and total M11"). DoD **S7 met** with
  evidence: CP online, `cbd`/`rild`/`rild1`, LTE registration, outgoing/incoming calls with voice (ABOX VSS), SMS both
  ways, `ofono`/`rild`/`a50-audio-route` masks absent and `bluebinder` masked at runtime, built-in command line = the
  three M12 power masks only, multi-user `running`/0 failed, audio on the droid card, Wi-Fi association proven on the
  same stack, stock restored+verified after every boot. Logs: `log/2026-11-29-M11.1-modem-contract.md`,
  `2026-11-29-M11.2-modem-ipc.md`, `2026-11-30-M11.3-ril-ofono.md`, `2026-11-30-M11.4-modem-integration.md`.
- **Publication:** `reproduce/m11-modem/` now **116 patches** (114 + the two R13 commits),
  `clean_source_commit 3afe1e18b`, tree `4ad9fb53…`; rebuilt and validated today — **DTB, I9 cpio and I9 init still
  equal the phone-tested S7 build**, config resolves without drift, guard/sense pass, masks correct, `-a50-m11`.
  Record: `reference/m11-modem/publication-m11-validation.json`. The clean Image is not hash-locked and not flashed.
- **R13 (ABOX fault storm):** root cause confirmed (RDMA2 `RDMA disable timeout` -> `hw_free` unmaps
  `IOVA_RDMA_BUFFER(2)` -> DSP reads `0x91200500`). Two mitigations merged: rate-limited report (S8) + deferred
  `printk` with the page-table entries folded in (S9), on clean `a50-m11-wip` (`3105ffc94`, `3afe1e18b`) and in the
  publication. **Containment is not proven:** the X1 fault-injection boot produced 50 rate-limited deferred reports (the
  report path no longer stampedes) but the ABOX **fault worker still prints one unthrottled `dev_err` per fault**, the
  console stalled and the diagnostic softlockup setting panicked at 336 s; the injection (unbinding a live ABOX parent)
  also blocked ~2 min inside the driver, so it is too invasive a method. **M12 items:** throttle the fault-worker
  report, contain the DSP stop (no unmap on timeout / force-stop / reset), and find a safer injection.
- **Test-procedure lesson from X1:** never stream a test tone to the primary sink unmuted (the 440 Hz sine was loud on
  the loudspeaker; the owner asked to stop it). Use a muted sink or a null sink for injection tests. The device
  auto-restored: stock `4.14.194` up 19:20:34, pre-flight passed, fsck clean 7271 files, calibration matches.
- **Post-M11 follow-ups:** (1) **A2DP C7 — DONE 2026-12-01** at home on the S9 images: paired, sink present, 3 s tone,
  **owner heard it** (`log/2026-12-01-post-M11-c7-a2dp.md`, `reference/m11-modem/m114c7s9c-*`; stock restored, pre-flight
  passed, fsck clean 7274 files). Two harness bugs found and fixed on the way (gate matched `BUG:` inside `DEBUG:`
  lines; dump wait 540 s < the 900 s timer, fixed to 1080 s, plus one manual baseline restore via heimdall).
  (2) uplink call voice is **recorded as working** by owner decision; (3) Wi-Fi power-save/latency tuning.
- **Recorded reminder (owner, 2026-11-30):** do **not** repeat the X1 fault injection with the current images. Carried as ticket `tasks/M12.1-r13-storm-containment.md` — throttle the ABOX fault-worker report, contain the DSP stop (no unmap on `RDMA disable timeout` / force-stop / reset), then one **muted** injection boot with a test-only hook (never unbind a live ABOX parent; no audible tone). Plan note in `docs/05-plan.md` (M12), risk R13 updated.
- **Next milestone:** **M12 — power, battery/charger, suspend, devfreq, USB modes.** Tickets written 2026-12-01 (see above); the
  plan's M12 scope (remove the three power masks, CMU_PERI/CMU_CMGP real clocks replacing ADR-0007/0010, touch
  power-down, hall transitions, USB re-enumeration, app open/close memory review, CPU/AUD DVFS) plus the R13 items
  above is the starting point. Start it only when the owner says so.
- **Kernel trees:** clean `src/m11/wip-kernel` **`a50-m11-wip` `3afe1e18b`** (tree `4ad9fb53…`, clean);
  `src/m10/a2-kernel` on `a50-m11-s9-test` `d705229fb` (clean); `src/ack-6.18/common` `a50-usb/4fbb731f5`;
  `src/m10/clean-kernel` `a50-audio/7e7c6cd6c`.
- **References:** `reference/m11-modem/` holds the per-boot inputs/results (m114s7, m114s7w, m114c7, m114s8, m114s9,
  m114x1), the two clean R13 patches (`r13-clean-patches/`), the I9 init deltas and the publication validation.

## S7/S7w session (2026-11-30, superseded by the M11 closure above)
- **S7 (M11 DoD boot test) done 2026-11-30 16:31–16:48.** Log `log/2026-11-30-M11.4-modem-integration.md`. One
  variable against S3: the bluebinder disable mechanism (built-in cmdline mask -> runtime mask, I9).
  - Boot dump's command line carries **only** the three M12 power masks; `M114S7_BUILTIN_BLUEBINDER_MASK=absent`.
  - `bluebinder.service`: `LoadState=masked`, `UnitFileState=masked-runtime`, `inactive/dead`, `NRestarts=0`, link
    `/dev/null` (M6.4 status unit sees `Result=success` at 60/120/201/340 s). No crash loop.
  - Modem: ONLINE at 33.5 s, cbd/rild/rild1 running, ofono active `enabled` `NRestarts=0`, `/ril_1` registered on
    **LTE**, SIM present, data attached. `SystemState=running`, `NFailedUnits=0`, `multi-user.target` active.
  - Audio on the droid card from boot (`sink.primary-out` default), audio HAL running, calibration equal.
  - Soak: same-boot rerun 200–795 s (`tools/m11/collect_m114s7r.sh`), no state change, 0 failed, 0 faults. Dump at
    900 s has no fault signatures; EFS hash and calibration unchanged.
  - **Limits:** Wi-Fi `wlan0` present but not associated (USB SSH); Bluetooth soft-blocked, so no `hci0`/A2DP;
    `collect_m114s7.sh`'s soak loop had an integer/fraction bug (rerun covered it); the runner's late snapshot timed
    out (`late=124`, 420 s budget < time to uptime 850) — dump + rerun cover the end of the boot.
  - **Restore:** rollback 16:48:09, stock 4.14.194 16:48:23, pre-flight passed, fsck clean 7269 files,
    post-restore calibration matches, battery 99%. **No test active.**
- **S7w 17:44–18:01 (Wi-Fi regression half, same images): passed.** Saved profiles unbound from `swlan0` in
  NetworkManager memory only; `wlan0` associated 162.6 s (5 GHz, -38 dBm, 150/200 Mbit/s), IP present, gateway
  reachable. Modem/bluebinder/soak unchanged (9 heartbeats, 0 failed), late snapshot at 850 s reached (780 s
  budget now correct), timed dump at 900 s with 0 faults, stock restored, pre-flight passed, fsck clean 7267 files.
  Log section "S7w"; inputs `reference/m11-modem/m114s7w-inputs.json`.
- **Remote session (C7 attempt 17:24, owner had no speaker): panicked at 88 s** before any C7/Wi-Fi step —
  3339 ABOX `[READ]` faults at `IOVA_RDMA_BUFFER(2)+0x180`, printed from the modem IPC softirq, held CPU0 44 s;
  `BOOTPARAM_SOFTLOCKUP_PANIC` dumped and reset; stock restored automatically. **Risk R13**; the storm did not
  recur in S7w (2 clean boots since). Proposed: rate-limit the SysMMU fault report, then diagnose the RDMA2
  `hw_free` lifetime — needs an owner decision on scope.
- **Publication (18:07–18:13, host-only):** `reproduce/m11-modem/` added (114 patches, I9 runtime, resolved config);
  `python3 -I tools/reproduce_m11_modem.py --jobs 16` reconstructs tree `6b643fe1…` and **DTB / I9 cpio / I9 init
  equal the phone-tested S7 build** (`reference/m11-modem/publication-m11-validation.json`). The clean Image is
  not hash-locked (the tested build had diagnostics) and is not flashed. Shared `tools/reproduce_m8.py` untouched.
- **R13 work done 18:32–19:09 (owner "work on it"):**
  - **Root cause confirmed** (S8, with the rate limit keeping the full log): RDMA2 STOP returns
    `RDMA disable timeout[2]` (the DSP never clears the enable bit), then `hw_free` unmaps `0x91200000` and the
    DSP keeps reading `0x91200500` (110 faults). The panic is a console-flush stall: even 110 reports held CPU0
    46 s, so message count was not the amplifier — the console flush from softirq was.
  - Two kernel commits on `a50-m11-s9-test` (S8 `10121008d`, S9 `d705229fb`): rate-limit the report, then report
    through `printk_deferred` with the page-table entries folded in. Images `boot-m114s8.img` (`c5d545d5..`,
    panicked at 88 s, storm reproduced) and `boot-m114s9.img` (`e3ff92ab..`).
  - **S9 boot clean to 900 s** (soak, late snapshot, 0 faults, stock restored, fsck clean 7265 files), but the
    storm did not occur (it is intermittent, 2 of 8 boots), so storm containment is not yet observed. Options
    recorded: deliberate fault-injection boot, workqueue-based report, or DSP-stop containment (M12 candidate).
- **Next action:** (1) A2DP C7 at home with the speaker (`tools/m11/run_m114c7.sh 192.168.180.177`) — the last
  functional M11 item; (2) optionally validate storm containment (fault injection or more soak boots); (3) then
  close M11.4 / M11 and record the DoD evaluation.
- **Outer Git:** `main` **b974b98** (parent 03fb8f2) holds the M11.4 host prep; the S7 run evidence/tools are being
  committed next. Kernel worktrees: `src/m10/a2-kernel` on `a50-m11-s7-test` `486ffe163` (clean),
  `src/ack-6.18/common` `a50-usb/4fbb731f5`, `src/m10/clean-kernel` `a50-audio/7e7c6cd6c`, `src/m11/wip-kernel`
  `a50-m11-wip` `29a4b4bbd`.

## M11.4 host prep (2026-11-30, earlier in the same day; kept for the build/verification record)
- **M11.4 host prep (ticket now in-progress):**
  - Confirmed only one M5 HAL mask remains: built configs carry the three M12 power masks plus
    `firmware_class.path`/`log_buf_len`; `rild`, `ofono` and `a50-audio-route` masks are absent.
  - **New S7 build** (`tools/m11/build_m114s7.py`, branch `a50-m11-s7-test` = `a50-m11-s3-test` `486ffe163`, clean;
    no kernel source change): `src/m10/boot-m114s7.img` **39325cfb7a23a1e1** (33470464 B),
    `src/m10/dt-m114s7.img` **453003147941bee1** (8388608 B). Runtime **I9** = I8 + a runtime mask link
    `/run/systemd/system/bluebinder.service -> /dev/null` (`tools/m11/make_i9_runtime.py`,
    `reference/m11-modem/i9-init-delta.patch`); the built-in ` systemd.mask=bluebinder.service` word is gone.
  - **Verification** (`tools/m11/verify_m114s7.py`, `reference/m11-modem/m114s7-verification.json`): config delta vs
    S3 is exactly `CONFIG_CMDLINE` + `CONFIG_INITRAMFS_SOURCE`; cmdline differs only by the removed bluebinder mask;
    **DTB and `dt-m114s7.img` are byte-identical to S3**; Image and cpio differ as expected.
  - Prepared: `tools/m11/run_m114s7.sh` + `tools/m11/collect_m114s7.sh` (mask words, runtime mask link, bluebinder
    `LoadState`/`NRestarts`, ofono/modem, multi-user, audio/Wi-Fi/Bluetooth/input/userdata regression, calibration,
    EFS hash, store-only 6.18); inputs pinned in `reference/m11-modem/m114s7-inputs.json` (14 hashes). Build record
    `reference/m11-modem/m114s7-build-results.json`; build log `src/m11/s7-build/build.log`.
- **Outer Git:** `main` **b974b98** (pushed to origin/main; parent 03fb8f2) records this M11.4 host prep. Kernel
  worktrees: `src/m10/a2-kernel` on `a50-m11-s7-test` `486ffe163` (clean, built into `src/m10/m114s7-out`),
  `src/ack-6.18/common` `a50-usb/4fbb731f5`, `src/m10/clean-kernel` `a50-audio/7e7c6cd6c`, `src/m11/wip-kernel`
  `a50-m11-wip` `29a4b4bbd`.
- Superseded by the S7 result above; the images were flashed and the test ran on 2026-11-30.

## M11.3 handoff (2026-11-30, closed; superseded for the next action)
- **M10 closed 2026-11-29.** `tasks/M10.4-audio-integration.md` done; log `log/2026-11-26-M10.4-audio-integration.md`.
  - S6: speaker heard via `paplay`; microphone via `parecord` (-57 dBFS ambient, not hiss).
  - Earpiece audible in M10.3; headset/mic paths recorded vs stock.
  - PulseAudio on `module-droid-discover` from boot; multi-user `running`, 0 failed units.
  - ADR-0005 retired; ADR-0010 for CMGP clocks.
- **Key fix found in M10.4:** `CONFIG_COMPAT_32BIT_TIME=y`. Without it every 32-bit Android service (audio HAL, CAS,
  DRM, media.omx, camera_service) crash-looped on compat `clock_gettime` = ENOSYS. The vDSO falls back to the syscall
  under ARM erratum 858921.
- **Source:**
  - Clean `src/m10/clean-kernel` `a50-audio` at `7e7c6cd6c`; tree `e40c5440…` = WIP `src/m10/b2-kernel`.
  - Public profile `reproduce/m10-audio/`: 99 patches, I6 runtime. Its full public build's DTB/cpio equal the
    phone-tested C6 build (`reference/m10-audio/publication-m104-validation.json`). The clean image itself is not
    flashed.
- **Test images for audio work:** `src/m10/boot-m104c6.img`/`dt-m104c6.img`: branch `a50-m10-m104c4-test` + I6
  runtime; `tools/m10/build_m104c6.py`.
- **Open items:**
  - **A2DP regression re-check** deferred by the owner. C7 is ready: `tools/m10/run_m104c7.sh <stock-ip>`, needs
    the speaker in pairing mode from ~150 s.
  - Camera provider crash in `libexynoscamera3` (M14). ADR-0006 placeholder can go once media.omx is proven (M14).
  - DSP and CPU DVFS (M12). Headset jack detection not ported. `abox_dump`/hwdep nodes left out.
- **Phone:** stock, verified after C6 (pre-flight passed, fsck clean, calibration matches, Bluetooth off). Home Wi-Fi
  192.168.0.171 (office 192.168.180.35). **No test active.**
- **M11 tickets written** (2026-11-29): `tasks/M11.1-modem-contract.md` (stock contract, read-only, and the EFS
  dependency for an owner/ADR decision), `M11.2-modem-ipc-core.md`, `M11.3-ril-ofono.md` (S7),
  `M11.4-modem-integration.md` (DoD; the remaining built-in `bluebinder` mask needs a clean replacement or a plan
  change).
- **M11.1:** contract complete (`log/2026-11-29-M11.1-modem-contract.md`, `reference/m11-modem/m111-stock-reads.txt`).
  - cbd/rild are 64-bit; the CP image is in `radio` (sda16); nodes `umts_*`, `multipdp*`, `rmnet0-7`.
  - CP secure boot is EL3 SiP SMCs plus a plain PMU sequence.
  - **ADR-0011:** the modem gets a RAM copy of its six EFS files from a transient read-only mount; EFS is never
    written.
  - Port boundary and boot plan M1-M3 written. M11.1 closed.
- **M11.2 done 2026-11-29** (`log/2026-11-29-M11.2-modem-ipc.md`, `tasks/M11.2-modem-ipc-core.md`):
  - **CP online on 6.18 (boot test M5):** `s337ap->state changed (BOOTING -> ONLINE)`, `cbd: Boot up process done!!!`.
    cbd, rild and rild1 are running; rild holds `umts_ipc0`/`umts_rfs0`, rild1 holds `umts_ipc1`; `rmnet4` is open.
    No faults or regressions; EFS hash unchanged; stock restored, fsck clean.
  - Path there: M1 mailbox/shmem → M2 ACPM window → M2r umts nodes → M2s DT `boot_devices` (by-name links) →
    M3 ADR-0011/0012 EFS RAM copy (`NV validation done`) → M4 device-policy radio exception (oops) →
    M5 `samsung,cp-main-offset`.
  - **Source:** clean WIP `src/m11/wip-kernel` `a50-m11-wip` = `a50-audio` `7e7c6cd6c` + 12 commits
    (`reference/m11-modem/m112-wip-patches/0001-0012`). Full build OK; modem_v1 has 41 style warnings (mcu_ipc 0).
  - **Test images:** `src/m10/boot-m112m5.img` / `dt-m112m5.img` (branch `a50-m11-m5-test` + I8 runtime;
    `tools/m11/build_m112m5.py`, `run_m112m5.sh`).
  - **I8 runtime** (`tools/m11/make_i8_runtime.py`): I6 + `a50-modem-efs.service` (ADR-0011/0012) + device policy
    `tools/m11/prepare_policy.sh` (allowlist: all char devices, read+mknod of the audited radio partition only).
- **M11.3 done 2026-11-30** (`log/2026-11-30-M11.3-ril-ofono.md`):
  - **S1** (M5 build, dump timer 900 s): LTE as stock. Outgoing call `active`; SMS sent and received. No call voice;
    touch broken.
  - **S2** (MIP4 DT event-format fallback): touch works; call from the dialer; SMS from the messaging app.
  - **S3** (ABOX VSS voice path):
    - VSS mapped; `ABOX_START_VSS` on modem online;
    - outgoing and incoming calls `active`;
    - the owner hears the far end (earpiece and loudspeaker);
    - uplink apparently works (phones held together; stock fails, M0.5; re-check with the phones apart).
    0 failed units; EFS hash equal.
  - **Images:** `src/m10/boot-m113s3.img` / `dt-m113s3.img` (branch `a50-m11-s3-test` + I8 runtime;
    `tools/m11/build_m113s3.py`, `run_m113s3.sh`).
  - **Clean WIP** `src/m11/wip-kernel` `a50-m11-wip` = `a50-audio` + 15 patches (`reference/m11-modem/m112-wip-patches`).
  - Office phone address 192.168.180.177 (host key verified); home 192.168.0.171.
- **Next: M11.4** (M11 DoD, `tasks/M11.4-modem-integration.md`):
  - The built-in command line still has `systemd.mask=bluebinder.service` (ADR-0008), the last M5 HAL mask. Replace
    it with a runtime unit mask, or record a plan change. The `repowerd` / autosuspend / `sleep.target` masks stay
    until M12.
  - Regression boot: multi-user with the modem; audio, Wi-Fi, Bluetooth, and the deferred A2DP re-check (C7, owner's
    speaker).
  - Publication refresh: a public reproduce profile for M11 (clean WIP + I8 runtime).
  - Optional: uplink re-check with the phones apart.
- **Phone:** stock, verified after M11.3 S3 (pre-flight passed, fsck clean, calibration matches). **No test active.**

## M10.4 handoff (2026-11-26 to 2026-11-29, closed)
- **Active ticket:** `tasks/M10.4-audio-integration.md`, log `log/2026-11-26-M10.4-audio-integration.md`. **C1** (2026-11-29): vendor.audio-hal is one of six services (with cas,
  widevine, media.omx, camera provider, camera_service) dying ~0.5 s after start with SIGSEGV/SEGV_MAPERR in the
  main thread; no tombstones. **C2:** the six crash-looping services are exactly the 32-bit hwbinder
  ones (32-bit plain-binder drmserver runs; 64-bit services fine). **C3:** strace shows compat `clock_gettime` = ENOSYS (vDSO falls back
  under erratum 858921), libc++ `system_error` loop, stack exhaustion. Cause: `CONFIG_COMPAT_32BIT_TIME` unset since
  M2.2. **C4** (`CONFIG_COMPAT_32BIT_TIME=y`): audio HAL, CAS, DRM, media.omx,
  camera_service run; audio HAL registers IDevicesFactory; 0 signal-11 restarts (camera provider still crashes in
  libexynoscamera3, M14). **C5:** overlay unmounted at runtime, PulseAudio loads module-droid-discover
  (droid_card.primary, sink.primary-out, source.primary-in); the HAL drives RDMA7/WDMA3/WDMA4+RDMA0 itself; TFA
  cold-starts with the preserved calibration; **paplay heard by the owner**. parecord failed (collector dir
  permission). **C6** (I6 runtime, ADR-0005 hook removed; ADR-0005 retired): multi-user
  running, 0 failed units, PulseAudio on module-droid-discover from boot with stock sinks; **paplay heard (owner)**;
  parecord -57.2 dBFS ambient (not hiss). **Publication:** `reproduce/m10-audio/` (clean `a50-audio` `7e7c6cd6c`, 99 patches, I6 runtime);
  the public build's DTB/cpio equal C6. **Remaining M10.4:** A2DP (C7 prepared: `tools/m10/run_m104c7.sh 192.168.0.171`, owner's speaker
  in pairing mode from ~150 s), handoff. Images for further tests: `src/m10/boot-m104c6.img`/`dt-m104c6.img` (branch `a50-m10-m104c4-test` + I6).
- **M10.3 closed 2026-11-26** (`log/2026-11-22-M10.3-tfa9872.md`):
  - Earpiece audible (B2h2), loudspeaker audible through TFA9872 + ABOX speaker protection (B2b5).
  - Headset/mic paths recorded against stock (B2m).
  - CMGP clocks: ADR-0010.
- **Kernel source for audio:**
  - WIP `src/m10/b2-kernel` `a50-m10-b2-wip` at `5f22a49c5` (TFA series, high-res timers, tfadsp.bin node).
  - Last phone-tested images: B2b5/B2m (= B2b4 build, branch `a50-m10-b2b4-test`).
  - Clean `src/m10/clean-kernel` `a50-audio` at `332858bf8` (no TFA series yet).
- **Facts M10.4 needs:**
  - The speaker needs the ABOX realtime streams RDMA7/WDMA3/WDMA4 started like the stock HAL (stop_threshold =
    boundary, never read/written) alongside RDMA0. 6.18 ALSA returns EIO after 100 ms if a reader/writer waits on
    them.
  - Direct ALSA mic capture gives room sound on both kernels (UD2 hiss was seen through PulseAudio/HAL in M0.4).
  - vendor.audio-hal crash-loops on 6.18 (SIGSEGV every ~5 s, seen in B2b).
- **Phone:** stock, verified after B2m (pre-flight passed, fsck clean, calibration matches). Home Wi-Fi 192.168.0.171 (office
  192.168.180.35; same host keys). **No test active.**

## M10.3 handoff (2026-11-22 to 2026-11-26, closed)
- **Active ticket:** `tasks/M10.3-codec-amplifier.md`, in progress. Read latest log
  `log/2026-11-22-M10.3-tfa9872.md`. B1 codec and **B2a amplifier probes pass**. No speaker output or hardware
  DSP RPC exercised; M10.3 remains open. Owner policy: preserve existing amplifier calibration, stop if invalid;
  no EFS/recalibration. Stock pre/post calibration reading matched privately (`b2a-calibration-preserved.json`).
- **B2a:** TFA9872 recognized at **0.440721 s**, 5-0034 on 11d10000.hsi2c; transport provider registers 0.465260 s;
  Tfa9872.cnt loads 23.401212 s (vendor-mount retry). At 150/390 s: probe_only=Y, firmware_ready=1, MTPEX=1,
  RDC nonzero/non-FFFF, raw reg/rw interfaces absent. **352 controls**, four added TFA names exactly as stock,
  none removed vs B1; stock-matching card0 PCMs. Control semantics/routing/playback still untested.
- **Regression:** owner sees recognizable Ubuntu Touch UI; multi-user 168.846668 s, running/0 failed units at
  200 and 390 s, userdata rw, input/wlan0/hci0 present (Wi-Fi not joined, BT traffic untested), direct DMA
  1139/1488 frames, no copy/fallback/acquire-timeout increments. Stream and complete dump through sync
  **431.081767 s**, no oops/panic/SError/BUG/IOMMU faults. Existing boot-protocol + two iommu.c:612 WARNs remain.
- **Phone verified after B2a:** automatic stock restore **2026-11-22 01:42:39 +06:00**, 4.14.194 boot **01:42:54**,
  live DTB/DTBO/BOOT hashes pass, fsck clean **7189/3440640 files, 1979154/13745152 blocks**, 100% Charging;
  home Wi-Fi SSH verified; post-restore calibration read matches. **No test active; no action needed.**
- **B2h (2026-11-22 14:04, owner present):** first stream, earpiece: 6/6 tones ran (RDMA0 -> UAIF0, IPC 38 -> 268,
  no faults), **owner heard nothing**. Candidate: mainline RT5665 lacks stock MX-7D=0x0101 init (IF1 DAC2 reads empty
  slots 2/3). Also UAIF0 BCLK 1508502 Hz (-1.8%, AUD divider rounding; separate fix). Stock restored 14:12:30, pre-flight
  pass, fsck clean 7188 files. `b2h-results.json`.
- **B2h2 (2026-11-22 18:19, owner present): earpiece AUDIBLE.** B2a + clean 31e5ef26e (RT5665 MX-7D=0x0101 at UAIF0
  link init; test a50-m10-b2h2-test 616b18207, BOOT 58013fd8…). Gate 07d: 0101, 113/113 controls, 6/6 tones, codec DAPM
  IF1 DAC2 -> DAC L2 -> Mono MIX -> MONOOUT on, IPC 38 -> 268, no faults. 6.18 USB link re-enumerates repeatedly: run
  collectors detached on the phone (`collect_b2h2r.sh` rerun in the same boot). `b2h2-results.json`.
- **B2h3 (2026-11-22 18:45, owner present):** + clean `cd4991938` (CLK_DIVIDER_ROUND_CLOSEST on AUDIF/UAIF0-2/DSIF;
  test `ea1b92041`). AUDIF 73728003 / UAIF0 BCLK 1536001 Hz = stock dividers /16, /48 (was 69391062/1508502). Owner
  missed the six scheduled tones, heard a same-boot replay. No faults. Detached collector survived USB drops.
  `b2h3-results.json`.
- **WIP `a50-m10-b2-wip`** now carries both fixes: `8af341da3` (MX-7D) and `4b59459bd` (dividers); `b2-wip-patches/0007-0008`.
  Clean `a50-audio` head `cd4991938`.
- **Phone last verified (B2h3):** stock restore 18:53:28, 4.14.194 up 18:53:42, pre-flight passed, fsck clean 7193 files.
  **No test active.**
- **B2b (2026-11-22 19:18, owner present): no speaker sound.** Gate passes (mtpotc/mtpex/Re25 in range), calibration
  equal to the private stock record before/after on both kernels; 114 stock speaker controls; side streams start. First
  TFA DSP write crashed the ABOX firmware (`data abort ... from calliope`, PC=0, R14 in the 0x80582000 window), then all
  IPC timed out. Collector bug (stale probe-only gate) needed a same-boot rerun (`collect_b2br.sh`). `b2b-results.json`.
- **Phone last verified (B2b):** stock 19:26:22, pre-flight passed, fsck clean 7205 files, calibration matches.
  **No test active.**
- **Comparison:** stock firmware log shows REALTIME_START -> `TFADSP_init` before the 1646-byte TFA blob is accepted
  (private stock window/DRAM/log in `src/m10/b2c2-stock/`). **B2b2** (stock stream timing, same images): the firmware
  reached `ERAP out channel start - SPK_Lib_On: 1` but faulted again before `TFADSP_init` (PC=0); its log shows IPC
  messages handled one per 4 ms tick, ~75 ms behind (stock: ~0.2 ms apart). 6.18 config lacks
  `CONFIG_HIGH_RES_TIMERS`, so `abox_process_ipc()`'s `usleep_range(10, 100)` lasts a tick. Stock restored, fsck clean,
  calibration unchanged. **B2b3** (`CONFIG_HIGH_RES_TIMERS=y`): the firmware now keeps pace with the
  kernel but still never ran `TFADSP_init` and faulted on the first TFA message. Cause: the stock DT loads `tfadsp.bin`
  (NXP speaker-protection library) into ABOX DRAM (`abox/ext_bin@0`, area 1, offset 0x502000); the 6.18 DT did not.
  **B2b4** (DT loads `tfadsp.bin`): `TFADSP_init` done, TFA blob executed,
  `tfadsp_is_configured()=1`, amp cold-started, no crash. The test's aplay/arecord side streams got EIO after 100 ms
  (6.18 ALSA no-progress timeout; ABOX consumes them, stock pointers stay 0), so the speaker path stopped. **B2b5** (same images; realtime streams started like the stock HAL): **speaker
  tone audible (owner)**; NXP library initialised, amp configured with the preserved calibration, speaker path held
  for the whole tone, no kernel errors. Stock restored, fsck clean. WIP has `a0cd8b066` (high-res timers) and
  `099037655` (tfadsp.bin DT node); clean `a50-audio` has `332858bf8` (high-res timers; tfadsp node waits for the TFA
  series). **B2m** (owner: no headset, ambient mic): headset 112/112 and mic 117/117 stock settings applied on
  both kernels; mic-path codec registers and DAPM identical; ambient WDMA1 capture -50.4 dBFS stock vs -55.9 dBFS
  6.18, same character. Stock restored, fsck clean. **CMGP clocks:** ADR-0010 (Accepted) keeps the measured fixed clocks until M12.
  **M10.3 closed 2026-11-26.**
- **Next B2b:** enforce existing-calibration validation at startup, review/exercise DSP transport and select stock
  routes for a supervised low-volume tone. Do not merely disable probe_only before that review/gate. Fresh owner
  presence and pre-flight required for the next flash. Temporary CMGP fixed providers are prototype only;
  native clock integration or explicit disposition needed before final acceptance. M10.4 PulseAudio not started.
- **Clock prerequisite B2C passed:** unchanged B1 image measured identical CMGP registers at 80/150/390 s;
  IPCLK **99937500 Hz**, PCLK **199875000 Hz**, gates enabled. Corrected late capture timeout works.
  `b2c-results.json`. Same cable used successfully; no evidence establishes it is faulty.
- **Source candidate:** `src/m10/b2-kernel` **a50-m10-b2-wip/bedf87ffc**, clean. First five patches through
  **2ba9b7efa** are the B2a-tested changes. Sixth patch retains probe ID for status (B2a reports an unset field
  as 0x0000); **compiled, unflashed**. `reference/m10-audio/b2-wip-patches/`, 39 affected files replay exactly;
  first five source changes equal B2a. Native production handler ASan/UBSan tests 15 pass, size-check mutant rejected.
- **Test checkout:** `src/m10/a2-kernel` **a50-m10-b2a-test/95299e7f027a4c9b37523e1b4a804b978c9cdfb8**, clean.
  Clean `src/m10/clean-kernel` stays **a50-audio/a0a748616**, common **a50-usb/4fbb731f5**, clean. B1 branch retained.
  Dev `b2-dev-out` has no timed diagnostic and must not be flashed. Latest dev object includes unflashed patch 6.
- **Frozen B2a inputs:** BOOT `src/m10/boot-b2a.img` **1383b47f2368ee9f60717d1901b05b448eed7475cc21741cf0b700f91e156feb**
  (33337344 B), DT `dt-b2a.img` **4a3aadafc2eccca395f4efa92029cea6f45ceec6d690b8e669cb91802f4d0cb7**.
  26 hashes `b2a-inputs.json`, immutable `b2a-as-built/`, raw/session `b2a-raw/`, `b2a-session-codex.txt` under
  src/m10. Exact config delta vs B1: TFA9872/SEC_SND_SYNCHRONIZED_IPC/I2C_EXYNOS5=y; same cpio, DUMP_AFTER=420.
  Linked binary probe_only=1 and NVM setters return unsupported; guard tests pass. Do not overwrite old manifests.
- **Publication:** `reproduce/m10-a1/` remains A1 only; stable M9 unchanged. B2 source is exported, not promoted to
  final clean branch or a validated public profile. Full profile refresh still pending M10.4.
- **Outer Git:** prep **8386bcf** pushed before B2a, parent f889166. Follow-up saves B2a evidence and patch-6
  metadata correction; destination origin/main. Owner present, USB connected, Claude idle through tests.

## B1 completed handoff (2026-11-22)
- **Active ticket:** `tasks/M10.3-codec-amplifier.md`, in progress. **B1r2 completed on the same cable** with the
  unchanged B1 image. RT5665 binds, supplies and card enumerate correctly; no audio playback/capture yet.
  B1/B1r were failed transport attempts, preserved separately. Cable fault is **not established**.
- **B1r2 result:** RT5665 `4-001b` on physical 13890000.i2c (DT i2c_6; Linux adapter i2c-4), driver bound;
  AVDD/LDO42 enabled 1.8 V, MICVDD/LDO40 enabled 3.3 V. Card has **348 controls** (A2c 153), seven board switch/
  wakelock names; card0 PCM list exactly matches stock/A2c (7 playback, 5 capture). DSP rSK1 ready 22.965843 s,
  reset count 0, active; ABOX SysMMU IRQ count 0, IPC IRQs 38. Owner sees recognizable Ubuntu Touch greeter/UI.
- **Limits:** 129/133 HAL names present on stock are present here. Missing: two deferred BT SCO controls,
  Samsung `Debug Buffer Switch`, known codec `Disable NG2`; 13 other XML names are absent on stock too.
  `host-contract.md` corrected: Debug Buffer Switch exists on stock. VBAT maps to a dummy regulator; stock only
  manages the two measured rails, physical VBAT wiring unverified. Control names only, no value/routing/PCM test.
- **Regression:** at 150 s: 1318 direct padded DMA frames, no copy/fallback/acquire-timeout increments, one Lomiri,
  userdata rw, input nodes present, wlan0/hci0 present (Wi-Fi association/BT traffic not retested). Multi-user at
  168.300660 s, systemd running/0 failed units at 201 s. Dump reaches sync 431.084349 s, no oops/panic/SError/BUG/
  IOMMU fault signatures. Early boot-protocol and two iommu.c:612 WARNs already occur in A2c; not newly introduced.
- **Collector correction:** late snapshot rc 124 is explained by a **200 s timeout starting at uptime ~150 while
  waiting for uptime 390**; needs at least ~240 s plus query. Stream rc 124 is its 390 s budget after starting at
  ~38 s (data through 428 s). Host USB shows **no extra runtime re-enumeration** this run, only scheduled reset.
  Do not attribute these timeouts to the cable/USB without evidence. Fix future collector budgets (late >=300 s,
  stream past 431 s) before the next test; as-tested scripts and manifests are preserved unchanged.
- **Phone last verified:** stock restored automatically **2026-11-22 00:39:24 +06:00**, 4.14.194 boot **00:39:38**,
  live stock DTB/DTBO/baseline BOOT hashes all pass; fsck clean **7173/3440640 files, 1978996/13745152 blocks**,
  94% Charging, home Wi-Fi SSH verified. **No test active.** Owner present, USB connected, Claude idle throughout.
- **Next:** B2/TFA9872 preparation, after the owner calibration choice (container defaults vs factory values from
  read-only EFS + a new ADR). No EFS or calibration change performed; no speaker/headset/microphone claim yet.
  M10.2 remains closed; M10.3 stays in progress. Fresh presence and pre-flight before a future flash.
- **Evidence:** `reference/m10-audio/b1r2-results.json`, `b1r2-control-comparison.json`, redacted B1r2 run/live/stream/
  dump/host USB/fsck files; log `log/2026-11-21-M10.3-codec-amplifier.md`. Private raw/session:
  `src/m10/b1r2-raw/`, `src/m10/b1r2-session-codex.txt`. 25 hashes in `b1r2-inputs.json`; B1 23 and B1r 25 preserved.
- **Clean kernel:** `src/m10/clean-kernel` **a50-audio/a0a74861668643df7d5925bf4a161e60ac18ea31**, clean,
  16 commits after M9. B1's two additional patches in `reference/m10-audio/b1-clean-patches/`, exact affected-file
  replay verified on A2 clean e548f4301; B1r2 validates the test branch carrying the same changes. A2's 14 patches
  remain in `a2-clean-patches/`. Common remains **a50-usb/4fbb731f5**, clean.
- **Test kernel:** `src/m10/a2-kernel` **a50-m10-b1-test/a3f5bd537ff9135dcfc0125b3fab02c5bc0529ce**, clean.
  Frozen `src/m10/b1-as-built/`; BOOT `src/m10/boot-b1.img` **0bc9daa42d77be747fea56ee46dc8b85ae999b6ce3770a5343b633138c76de90**;
  DT `src/m10/dt-b1.img` **f73a47e5bb741cfcad601e95e331be7d840980f4c46c3141b57f0631aa52693b**.
  B1r2 image copies are byte-identical; config delta from A2c RT5665/RL6231 only, same runtime cpio. No new build.
  Backup hash rechecked earlier this session: 22cb95a536489c89a738cae3105859c041a15b298c4140c6a1a018883f7bd896.
- **Publication:** full public profile `reproduce/m10-a1/` remains A1 only; stable M9 unchanged. A2/B1 public profile
  refresh pending M10.4; exported patches do not imply a completed public B1 validation build.
- **Outer Git:** session parent **8ddd814** on main (B1 prep/transport evidence pushed). This follow-up saves B1r2's
  successful same-cable retry, collector timing correction and verified restore; destination origin/main.

## Earlier handoff (2026-11-20, M10.2 A1 fixed; superseded by A2)
- **Active ticket:** `tasks/M10.2-abox-core.md`, in progress. **A1 normal DSP boot passes. Next A2:** DMA/interface
  children plus a test card matching stock seven playback/five capture PCMs. No A2 build/flash yet; codec/amp and
  PulseAudio remain M10.3/M10.4. Read the latest result in `log/2026-11-20-M10.2-abox-core.md` before older summaries.
- **Root fix:** DISPAUD CMU lacked its register-bus parent reference. The early DPU SysMMU probe could enable/release
  that shared parent before ABOX access; late DECON binding held it on. One `.clk_name = "dout_cmu_dispaud_disp"` line
  uses the standard upstream helper. A1i stalled at the post-version checkpoint; A1k reaches it with only that line
  changed. Normal A1l's tree equals failed A1b plus the same line. No delay, PLL rate/DVFS, config, DTB or runtime change.
- **A1l result:** ABOX probe complete **0.389565 s**, DSP rSK1 ready **21.939198 s**, readable version/reset count
  rSK1/0, runtime active. At 150 s: ABOX SysMMU faults 0, IPC IRQs 38, 1214 direct-DMA frames with no copy/fallback/
  acquire-timeout increments, input nodes present, userdata rw. Owner sees recognizable Ubuntu Touch UI. Multi-user
  reached **166.823078 s**, systemd running at 201 s. Timed work at **431.072694 s** (configured 420), sync completes;
  recovered log has no kernel/IOMMU fault signatures. `reference/m10-audio/a1l-results.json`.
- **Phone last verified:** stock DTB/DTBO/baseline BOOT restored **2026-11-20 22:10:22**; **4.14.194** booted
  **22:10:35**, home **192.168.0.171**, **100% Charging**. All three live partition hashes pass; fsck clean
  **7145/3440640 files, 1991708/13745152 blocks**. No test or root operation active. No button action needed.
  Owner was present/USB connected/Claude idle for each run. Fresh presence/pre-flight required for future phone work.
- **USB limitation:** extra re-enumeration **22:07:16**, descriptor timeouts -110, returns **22:07:38** on 7-1.
  SSH stream ends around 270 s; 390 s snapshot lost. Kernel still completes dump/reset at 431 s. Existing M12 USB
  issue remains; do not claim the port move fixed it. WLAN/hci0 present, but Wi-Fi association/BT traffic not retested.
- **Clean kernel:** `src/m10/clean-kernel` **a50-audio/c371ef348fb2a2c4f8a1131a2ab12afeb32c662e** (seven audio/clock
  commits after M9 e7a5bee84), clean. Fix cherry-picked from test 19572bce5. Test workspace `src/m10/a1i-kernel` now
  **a50-m10-a1l-test/7412efd15a6ece3b618783090f95a554d96c57ef**, clean. Common remains a50-usb/4fbb731f5, clean.
  A1g/A1h worktrees retain their diagnostic branches. A1j was built but not flashed; A1i0 was a host-only control.
- **Frozen A1l inputs:** 27 hashes verified; `src/m10/boot-a1l.img`
  **e999612e0aced2706d4d7559b00fbedcde8aa1290e8ceac77893a25271ea72b7**; DT `src/m10/dt-a1l.img`
  **9c04b0e045d5fe86274f56c13634922659201dd00ba01879260cd7221bf1fe65**. Immutable Image/config/DTB/cpio/System.map
  under `src/m10/a1l-as-built/`; raw/session `src/m10/a1l-raw/`, `src/m10/a1l-session-codex.txt`. Reused output
  `src/m10/a1i-out` can change; use frozen copies/source commits. Incremental helper validated byte-identical at
  unchanged A1i source. `reference/m10-audio/incremental-builder-control.json`.
- **Public build passed:** separate experimental **77-patch** profile `reproduce/m10-a1/`, **103** pinned inputs,
  clean tree **d3cf6e2ee82c5bc0e10c700112f41dff7eed8c70**. `python3 -I tools/reproduce_m10_a1.py --jobs 16` needs no
  private inputs. Full build/guard/sense/config checks pass; DTB/I5 cpio match A1l. Exact clean Image not phone-flashed.
  Validation `reference/m10-audio/publication-a1-validation.json`; workspace `src/m10/publication-a1/`. Seven clean
  patches in `reference/m10-audio/a1-clean-patches/`; stable 70-patch M9 lock/build remains unchanged.
- **Before ticket closure:** A2 PCM/card acceptance and explicit remaining regressions; GIC supplier-readiness guard
  and fault worker's GPR MMIO reads still need review. The clock fix resolves the boot stall, not all recovery paths.
  ADR-0005 audio-HAL deferral remains; no phone speaker/microphone test or calibration change performed.
- **Outer publication source commit:** **9483297** on main, after parent 1bdebd8, records all prior Claude M10.2
  evidence/tools plus the Codex fix/tests and validated public A1 profile. This final handoff follows it; destination
  **origin/main**. Earlier Claude work preserved; source/test branches are not merged into common.

## Earlier handoff (M9 done; M10.1 done; superseded by M10.2 review)
- **M9 done** (`docs/05-plan.md` M9 DoD evaluation). Wi-Fi S4 (M9.3) and Bluetooth S8 (M9.4: native BlueZ, ADR-0008;
  owner's speaker paired, A2DP tones heard) proven together on one boot (M9E2) with factory Wi-Fi/Bluetooth addresses
  from a transient read-only EFS mount (ADR-0009, runtime I5).
- **Source:** clean `a50-wlbt` (worktree `src/m92/clean-kernel`) head `e7a5bee84`; `patches/` 70, tree `4d65d4a5`;
  `reproduce/m8` builds the I5 runtime (public build byte-identical to M9E2). Test branch `a50-m92-w1-test`
  (`src/m92/test-kernel`); M9E2 BOOT `d41aa7f5f6a6bd6480dab133f3f5f2f48c3e3d80e820b511369759f617e0ade4`.
- **Phone:** stock 4.14.194 restored 2026-11-20 15:32:38, post-flight passed, fsck clean 7126 files, home
  **192.168.0.171**. Stock Bluetooth switched back off (urfkill). The M9E2 cleanup may have removed the shared JBL
  pairing; the owner re-pairs once on stock if so.
- **Open beyond M9:** Wi-Fi power-save/latency tuning; stock profiles bound to `swlan0` (one-time reconnect on 6.18);
  masked router BSSIDs remain in pushed history of earlier M9.3/B1 copies (owner decision on history rewrite).
- **Next:** M10 audio (S6). **M10.1 done** (`reference/m10-audio/host-contract.md`): codec on mainline `rt5665.c` (covers
  the HAL's mixer controls except `Disable NG2`); port ABOX core, vogue machine driver and TFA9872 (no kernel EFS
  I/O). Next ticket **M10.2 ABOX core** (boot tests A1, A2). Open owner decision: factory TFA calibration from EFS.

## Earlier handoff (superseded by M9 closure)
- **M9.3 done** (`log/2026-11-19-M9.3-wifi.md`): S4 on 6.18 (WPA2, DHCP, SSH over Wi-Fi, reconnect, rfkill off/on
  power-cycles the chip and reconnects in 3 s, private ioctls rejected, regression snapshot clean). Publication 66
  patches (tree 7574d5e9), public build passed. Open: `swlan0`-bound stock profiles (owner decision; recommend
  one-time reconnect), random MAC, power-save tuning.
- **Phone:** stock 4.14.194 restored 2026-11-20 00:53:14, post-flight passed, fsck clean 7072 files, home
  **192.168.0.171**.
- **Next:** `tasks/M9.4-bluetooth.md` — needs the owner's plan decision first (native BlueZ via stock `scsc_bluez.c`
  hci_dev vs the plan's bluebinder path; see M9.1 contract §6 B).
- Untouched uncommitted files from another session: `CLAUDE.md`, `docs/05-plan.md`, `docs/09-ut-blockers.md`,
  `docs/10-after-kernel-plan.md`.

## Earlier handoff (superseded)
- **M9.3** (`log/2026-11-19-M9.3-wifi.md`): W2s2 joined the owner's home network on 6.18 (WPA2, DHCP), SSH over
  Wi-Fi, ping 19/20, 20 MB in 17.5 s, NM disconnect/reconnect, faults 0. Found/fixed an RTNL self-deadlock
  (W2/W2d: custom regd applied from ndo_open). Stock-saved profiles are bound to `swlan0`; the test unbound them in
  NetworkManager memory only.
- **Branches:** clean `a50-wlbt` (worktree `src/m92/clean-kernel`) adds ec79c85aa import, d2ef6dd88 6.18 build,
  77a2a5e89 regd-outside-RTNL. Test `a50-m92-w1-test` (worktree `src/m92/test-kernel`). Build
  `python3 -I tools/m93/build_w2.py TAG [EXTRA]`; run `tools/m93/run_w2.sh IP TAG`. W2s2 BOOT = W2r
  `fb5cc4d18b6f8b903215b0ff2c6bea94066d3fb459f6443d26021ed5d4ff54cb`.
- **Phone:** stock 4.14.194 restored 20:17:00, post-flight passed, fsck clean 7067 files, home **192.168.0.171**.
- **Next (M9.3):** latency/throughput limits (vs stock), decide the `swlan0` profile handling, explicit regression
  and device-node checks, clean defconfig + publication refresh for Wi-Fi.

## Earlier handoff (superseded by M9.3 progress)
- **M9.2** (`log/2026-11-19-M9.2-scsc-core.md`): W1r2 booted the WLBT chip on 6.18 — CFG_REQ, EL3 SMC returns 0,
  firmware `MM_START_IND` (S620_E9610_R3-1_Y21W46A), NULL service start/stop, no faults. W1 found a DT alignment-cell
  bug, W1r a missing 9610 mif op (oops); both fixed.
- **Branches:** clean `a50-wlbt` (worktree `src/m92/clean-kernel`): 83722e28e import, e63c489a1 6.18 build,
  b6da265a1 DT, 39882bf6a recovery ops. Test `a50-m92-w1-test` (worktree `src/m92/test-kernel`) = H1 + same.
  Build `python3 -I tools/m92/build_w1.py TAG [EXTRA_CMDLINE]`; run `tools/m92/run_w1.sh IP TAG`. W1r2 BOOT
  `03650b8744c1af3145d04631b11bd08d4c92aa7a807f666a6212bc037c664467`, DT `2b674f36…6313442`.
- **Phone:** stock 4.14.194 restored 15:45:19, post-flight passed, fsck clean 7056 files, office **192.168.181.225**.
- **W1d (16:02-16:11):** chip boot repeated cleanly; the 39 s WARN is the known M7.2 display IOMMU warning, not SCSC.
  Phone restored 16:11:02, post-flight passed, fsck clean 7064 files.
- **Clean `a50-wlbt` now:** 6e0728cdf, b236e859f, acea68972, 3b5a7881d, 5032bdd3b (defconfig).
- **Publication:** 63 patches (tree 15fa201b), `reproduce/m8` config/lock refreshed, full public build passed
  (`reference/m92-scsc-core/publication-build-results.json`).
- **M9.2 done** (owner "yes"); device-node/ABI criterion moved to M9.3/M9.4.
- **Next:** `tasks/M9.3-wifi.md` — Wi-Fi station mode on upstream cfg80211 (boundary C of the M9.1 contract).

## Earlier handoff (2026-11-19, M9.1 done; superseded by M9.2 progress)
- **M9.1 done** (`log/2026-11-19-M9.1-scsc-contract.md`, result `reference/m91-scsc/contract.md`). Stock SCSC
  hardware/firmware/consumer contract recorded; chip boot is source-derived (the stock touch log stream overwrites the
  1 MiB ring before SSH at 19 s, and an rfkill toggle restarts only the Wi-Fi service). Wi-Fi service start measured.
- **Owner direction (2026-11-19):** prioritize 6.18-native mechanisms; port old Samsung features only when absolutely
  necessary. Boundary: core (M9.2) on request_firmware/wakeup_source/arm_smccc; Wi-Fi station via upstream cfg80211
  incl. SAE (M9.3); Bluetooth preferred as native `hci_dev` (stock `scsc_bluez.c`), which needs a plan change before
  M9.4 because the plan names bluebinder.
- **Phone:** stock 4.14.194, office **192.168.181.225**, Wi-Fi connected. Owner-initiated stock reboot at ~13:50 (C3)
  and one Wi-Fi rfkill block/unblock (C4); no flash, no root operation, no partition change since the S1 post-flight.
- **Next ticket:** `tasks/M9.2-scsc-core.md` (todo). First boot W1 = core only. Do not start without the owner.
- Kernel branches unchanged: common a50-usb/4fbb731f5, input a50-input/3bd96025f, runtime a50-m84-h1-test/3c651aa2d.

## Earlier handoff (2026-11-19, M8 done; superseded by M9.1)
- **M8 done** (owner: "Close M8 now"). DoD S3 (touch + power/volume keys) met by M8.5 S1; see the M8 DoD evaluation and
  plan change in `docs/05-plan.md`. M8.3 and M8.5 tickets done. Moved to M12: hall SW_LID/SW_MACHINE_COVER transitions
  (needs any magnet or cover), the intermittent USB re-enumeration (key-independent; S1 DWC3/UDC trace and
  `tools/m85/phone_usb.sh` are the starting point), and a controlled app open/close memory-retention review.
- **No phone boot for this decision.** Phone state unchanged from the S1 restore below (stock 4.14.194, fsck clean).
- **Next ticket:** `tasks/M9.1-scsc-contract.md` (todo; Wi-Fi/Bluetooth SCSC contract). Do not start without the owner.
- Kernel branches unchanged: common a50-usb/4fbb731f5, input a50-input/3bd96025f, runtime a50-m84-h1-test/3c651aa2d.
  Public build: `python3 -I tools/reproduce_m8.py --jobs 16` (58 patches).

## Earlier handoff (2026-11-19, M8.5 S1 complete; superseded by M8 closure)
- **Active ticket:** `tasks/M8.5-input-integration.md`, in progress. S3 touch/key delivery, interactive ten-minute soak,
  public build refresh and M9 ticket drafts recorded. **M8 is not closed:** hall transitions remain untested (owner has
  no magnet/cover), shared USB resets remain unresolved, and retained buffers need a controlled app-cycle review.
  Next: fixed-workload open/close cycles with a longer idle tail; hall events when a magnet/cover is available; retain
  calibrated USB tracing on the next authorized boot. Do not change keys or infer a new hall/power acceptance exception.
- **Phone last verified:** stock DTB/DTBO/baseline BOOT restored **2026-11-19 13:15:38**; stock **4.14.194** booted
  **13:15:52**, office **192.168.181.225**, **98% Charging**. Post-flight all partition hashes passed; fsck clean
  **7056/3440640 files, 1991960/13745152 blocks**. Complete 900 s dump recovered. No test active, no button action needed.
  Presence/USB/Claude idle were confirmed for S1; confirm owner presence again before a future flash.
- **S1:** flashed **12:59:47**, USB SSH **13:00:46**. Owner unlocked/used Settings and reports **"Responsive throughout;
  apps closed; back at Home."** Conservative interaction >=600 s; 25 samples span **720.63 s**. UI PID 3391 stayed stable,
  restart counts/faults zero, systemd running, four native/compat kbase/ION checks rc 0. Direct DMA **1996 -> 7025**,
  copy/fallback/skip/acquire-timeout counters zero. Volume Up/Down each three clean pairs, Power five pairs, no repeats.
  Power screen action remains deferred while repowerd is masked until M12. No raw touch coordinates or PIN saved.
- **Memory limit:** DMA-BUF 40 -> peak 92 -> 86 objects (181657600 -> peak 438743040 -> 409055232 bytes);
  UI RSS 407392 -> peak 495960 -> 487188 KiB. Some reclamation, but variable apps/short post-close interval cannot
  establish leak freedom or a leak. Follow-up stays open; no speculative allocator change made.
- **USB positive trace:** one extra re-enumeration **13:03:46**, port 7-1/PCI 06:00.4, device 5 -> 6. SSH/UI survived.
  DWC3 Suspend[U3] **219.553362 s**, Reset **219.702285**, ConnectionDone **219.752320**, Reset **219.818289**,
  ConnectionDone **219.864836**; calibrated trace has no loss or explicit gadget-disconnect call. Host power counters
  unchanged. This records a bus-reset sequence, not its cause; no USB fix established. Timed reset at 13:15:13 excluded.
- **Frozen S1 inputs:** `tools/m85/build_s1.py`, H1 source/config, only dump timer **420 -> 900**. BOOT `src/m85/boot-s1.img`
  **000cb21ecc255eb6afd12eb3cb0c437feafc97459226d58e00dc7126dd313507**; DT `src/m84/dt-h1.img`
  **44ef8b0a81dea33ef83683b9466c3b06234689e0fb0af511b9fc8abccde25151**. Config `src/m85/s1-out/.config`, portable copy
  `reference/m85-integration/s1.config`. All **34** hashes in `s1-inputs.json` reverified. Raw `src/m85/s1-raw/`, session
  `src/m85/s1-session.txt`, prep `src/m85/prep/`; public evidence/checklist/results under `reference/m85-integration/`.
- **Publication refresh passed:** **58** clean patches replay to tree **d83ea52a1943c916a3e2634acc2df8f9a381114e**;
  `reproduce/m8` LED config/lock/DTB expectation refreshed together, **81** inputs checked. Full public build, config,
  DTB/cpio and guard/sense checks passed in `src/m85/publication/`. Exact clean Image has not been flashed.
  New clone: `python3 -I tools/reproduce_m8.py --jobs 16`. M9.1-M9.4 tickets are **todo**, no M9 work started.
- **Publication source commit:** **a965dc9**, following parent 8edaa5d, records S1 evidence/tools and the validated
  58-patch build refresh. This final handoff/formatting update follows it; destination **origin/main**.
  Shared/kernel branches unchanged and clean:
  common **a50-usb/4fbb731f5**, input **a50-input/3bd96025f54968b930418c756141d958ad842495**,
  runtime **a50-m84-h1-test/3c651aa2d21cd9d7f1cde16e3251b4eb785bbd93**.
  See `log/2026-11-19-M8.5-input-integration.md` and `reference/m85-integration/s1-results.json`.

## Earlier handoff (M8.4 done; superseded)
- **Phone:** stock 4.14.194 (home **192.168.0.171**), post-flight passed, fsck clean 7096/3440640 files (H1 restore
  01:57:37). No test active.
- **M8.4 done** (`log/2026-11-19-M8.4-hall-vibrator.md`): vibrator works (`gpio-leds` "vibrator" on gpa2-1 + transient
  trigger = the `/sys/class/leds/vibrator` interface of the vendor HAL and hfd-service; owner felt three 300 ms pulses).
  Hall sensors (`gpio-keys` SW_LID gpa0-3 / SW_MACHINE_COVER gpa0-2) probe and are registered with logind; events not
  exercised (no cover/magnet), moved to M8.5 (owner Option B). Clean commits `67480e78f`, `3bd96025f` on `a50-input`.
- **Publication:** `patches/` intentionally stays at the 56-patch series locked by `reproduce/m8/sources.lock.json`
  (re-exporting rewrites all headers and breaks the locked hashes). M8.4 patches are in
  `reference/m84-hall-vib/h1-clean-patches/`. M8.5 does the 58+ patch export, lock refresh and validation build.
- **M8.3:** key checks met; still open only for the intermittent USB re-enumeration, which also occurs without keys
  (Codex K5/K6), cause unverified.
- **Next ticket:** `tasks/M8.5-input-integration.md`: S3 checklist, interactive soak, hall events with a magnet, M8
  publication refresh, M8 DoD.
- **Test base:** `a50-m84-h1-test` (`3c651aa2d`) = K1 test kernel + `a50-input`; build `tools/m84/build_h1.sh`; BOOT
  `src/m84/boot-h1.img`, DT `src/m84/dt-h1.img`.

## Earlier handoff (M8 publication, Codex; superseded)
- **Owner task:** commit and push all findings with a build path usable from a new clone. No new phone boot authorized
  or performed. Home **192.168.0.171** answers read-only phablet SSH, reports stock **4.14.194** at 01:13. Partition
  post-flight/fsck last verified during K8 below; no new root/partition check today.
- **Build gap fixed:** `tools/reproduce_m8.py` + `reproduce/m8/` reconstruct the 56-patch clean M8 tree and I4 runtime
  from pinned public inputs. README/patch docs point at this entry point. The exact clean image has not been flashed.
- **Validation:** two full builds passed: `src/m83/publish-m8-bootstrap/` and fresh staged-snapshot clone
  `src/m83/publication-clone/` with its own generated source/payload/output. All 79 locked inputs match publication;
  normalized configs/raw DTB/cpio match across paths. Optional caches supply only locked public Git objects/downloads.
  Storage/sense tests, tracked-input drift and dirty-source refusal checks pass. Public asset URLs return HTTP 200.
- **Publication source commit:** **4cea5f0bc2615dea7d83edd57f194b5b93d112b3** on outer **main** includes all M8.3
  K1-K8 evidence/tools, 56-patch export and public M8 build. This handoff update follows that source commit; remote
  destination is **origin/main**. `log/2026-11-19-publish-m8.md` and `reference/m83-publication/` record validation.
- **New-clone command:** `python3 -I tools/reproduce_m8.py --jobs 16`; prerequisites/outputs in `reproduce/m8/README.md`.
  No private inputs or existing src required. Clean build passes, but its exact Image has not been phone-flashed.
- **Kernel branches unchanged:** common a50-usb/4fbb731f5, clean a50-input/e0c2610f9, runtime a50-m83-k1-test/3a823204f.
  M8.3 remains open on the intermittent shared USB issue; key acceptance checks/export are met. M8.4 not started.

## Earlier handoff (2026-11-18, M8.3 K8 complete; superseded for publication state)
- **K8 result:** same P3 image/cable/5-1 port, calibrated private trace repeat. Zero unexpected host USB
  disconnects/errors; device number 18 throughout. Trace contains exactly START (38.932908 s) and END (390.951245 s)
  markers; all eight event enables read back 1 at both ends, zero losses/overruns on all CPUs. No USB-controller events
  occurred, so no positive USB-event control/fault diagnosis. 341 UDC samples (38.94-389.76 s), all configured; 399 host
  power samples active with unchanged suspend counters. K7/K8 clean does not clear K5/K6's intermittent failure.
- **Active ticket:** `tasks/M8.3-keys.md`. All three key acceptance checks met, including clean numbered export;
  ticket remains in progress on shared USB investigation. M8.1/M8.2 done with recorded M12 deferrals. M8.4 not started.
- **Earlier K7 result:** same P3 image/cable/5-1 port as K6 with private DWC3/UDC tracing. **Zero unexpected runtime USB
  disconnects**, zero address errors; device number 13 throughout. 343 phone UDC samples (37.38-389.08 s), all configured.
  Trace enabled at 37.388 s, frozen at 390.13 s, zero events and zero buffer overruns/drops on all 8 CPUs. Fault did not
  recur, so no diagnosis or fix established. No positive USB-event control after trace setup; instrumentation may affect
  timing. A clean run does not clear the intermittent failure in K5/K6.
- **Earlier controls:** unchanged P3 without keys reproduces on both paths: K5 four extra disconnects on 7-1/PCI
  06:00.4 (setup-address -71); K6 one on 5-1/PCI 06:00.3 at 18:19:48 (device 5->6). K6 host suspend counters remain
  unchanged across the drop, so ordinary host autosuspend is unsupported as its trigger. Root cause remains unverified.
  No spare cable available. Do not change keys/wakeup-source or claim another port fixes it.
- **Phone last verified:** stock DTB/DTBO/baseline BOOT restored **2026-11-18 19:23:16**; baseline **4.14.194** booted
  **19:23:31**, office **192.168.181.225**, **100% Charging**. Post-flight passed; fsck clean **7090/3440640 files,
  1991478/13745152 blocks**. Complete timed dump recovered; no recorded kernel fault signatures. No test active.
- **Next:** retain calibrated same-image USB tracing for an actual recurrence before choosing a code/power change.
  No further boot prepared/run. No button presses or recovery action needed during K8; owner instructed to keep setup
  still. Do not alter keys/wakeup-source or claim another port fixes the issue. Owner presence needed for future phone work.
- **K8 evidence:** `log/2026-11-18-M8.3-keys.md`, `reference/m83-keys/k8-results.json`, host USB/power records,
  `k8-late.txt`, `k8-trace-setup.txt`, `k8-trace-final.txt`, `k8-trace-stats.txt`, `k8-usb-trace.txt`, `k8-run.txt`,
  `k8-baseline-fsck.txt`. Raw `src/m83/k8-raw/`, session `src/m83/k8-session.txt`, prep `src/m83/k8-prep/`.
  Runner/watch/collectors/samplers/fsck rc 0; stream 124 expected. Live host follower terminated after restore as
  designed; unrelated host logs not published. All 24 input hashes verified after run. No source/functional change.
- **Inputs:** BOOT `src/m82/boot-p3.img`
  **295da8967c1afce2e6aeaad9b1a181023d7210919925296508ec3629892027ad**; DT `src/m82/dt-p3.img`
  **dbb3ce70d2d8e796c93af97cd1cf1ddacf626cc234c6f2526b46ff573dc643b4**. Same cable/current port 5-1/PCI 06:00.3.
  `tools/m83/run_k8.sh`, `collect_k8.sh`, `k8_phone_side.sh`, `watch_host_usb.py`. Private a50_k8 trace instance,
  64 KiB/CPU, boot clock, event & 1 DWC3 device-event filter plus seven UDC state/control events; no USB payloads.
  Backup freshly rehashed before K8: **22cb95a536489c89a738cae3105859c041a15b298c4140c6a1a018883f7bd896**.
- **Export complete:** patches **0001-0056** replay against ACK d9a614fed to **a50-input/e0c2610f9** tree
  **a92a29f0bfc9e99b91ab8184c8b9a781e7b0d8ad**. New 0055/0056 keys; first 54 only change Subject totals /54 -> /56,
  code payloads verified unchanged. `reference/m83-keys/clean-patch-replay.txt`, `clean-patch-inputs.json`. README and
  patches README updated. Power-key screen blanking stays deferred while repowerd is masked until M12.
- **Git:** outer HEAD **99b81eb**; all M8.3 K1-K8 tools/log/evidence, export and handoff edits uncommitted. No commit/push.
  Kernel worktrees checked clean: common **a50-usb/4fbb731f5**, `src/m75/runtime-kernel`
  **a50-m83-k1-test/3a823204f**, `src/m81/clean-kernel` **a50-input/e0c2610f9**. No build or branch switch.
- **Open owner question (from 2026-11-17):** history rewrite for `ccc4e48`/`f68ca87` identifiers, undecided.

## Earlier handoff (M8.2 done; next M8.3; superseded)
- **Phone:** stock 4.14.194 (office **192.168.181.225**; home 192.168.0.171), post-flight passed, fsck clean
  7071/3440640 files. No test active.
- **M8.2 done:** touch works on 6.18 (owner operated Lomiri by touch). Mainline `melfas_mip4` + format 8 + DT
  event-format fallback + zero-size fix; `patches/` 0001-0054 reproduce tree `a1fc593a`. Blank-state power and the
  start-up empty-interrupt storm moved to M12 (owner Option A, plan change). Log `log/2026-11-18-M8.2-touch.md`.
- **Next ticket:** `tasks/M8.3-keys.md`. Live DT has `gpio-keys`; M4.4 used gpa1-5 (vol up), gpa1-6 (vol down),
  gpa1-7 (power) but never booted with them; confirm against stock DT/4.14 source (power key may come from the PMIC).
  evdev is already enabled; `CONFIG_KEYBOARD_GPIO` (needs `INPUT_KEYBOARD`) is not yet.
- **Test base:** `a50-m82-p3-test` (`edd18a66c`; TEST ONLY READY_STATUS probe on top of P1 + `a50-input`); build
  `tools/m82/build_p3.sh`. Clean branch `a50-input` (`src/m81/clean-kernel`).
- **Open owner question (from 2026-11-17):** history rewrite for `ccc4e48`/`f68ca87` identifiers, undecided.

## Earlier handoff (M8.2 touch works; superseded)
- **Phone:** stock 4.14.194 (office **192.168.181.225**; home 192.168.0.171), post-flight passed, fsck clean
  7071/3440640 files. No test active.
- **M8.2 P3r:** touch works on 6.18; the owner operated Lomiri by touch (System Information showed 6.18, Terminal
  opened). Mainline `melfas_mip4` + event format 8 + DT event-format fallback + zero-size fix; DT node with the LDO
  (gpg3-1) as chip enable and gpa0-0 level-low IRQ; evdev enabled. `patches/` 0001-0054 reproduce tree `a1fc593a`.
  Log `log/2026-11-18-M8.2-touch.md`.
- **Open in M8.2 (acceptance 3):** the controller stays powered when the panel blanks, and it storms with empty
  interrupts (INT held low, READY_STATUS 0xa0) from probe until the first touch; stock storms too (265k IRQs) but is
  quiet later. Decide whether to fix now or carry with M12 power work.
- **Test base:** `a50-m82-p3-test` (`edd18a66c`) = P1 test kernel + `a50-input` + TEST ONLY READY_STATUS probe; build
  `tools/m82/build_p3.sh`; BOOT `src/m82/boot-p3.img`, DT `src/m82/dt-p3.img`. Clean branch `a50-input`
  (`src/m81/clean-kernel`).

## Earlier handoff (M8.1 done; superseded)
- **Phone:** stock 4.14.194 (office **192.168.181.225**; home 192.168.0.171), post-flight passed, fsck clean
  7060/3440640 files. No test active.
- **M8.1 done** (`log/2026-11-18-M8.1-i2c.md`): the M4.4 freeze bisects to the 6.18 CMU_PERI clock driver (T1 vs T3,
  hard lockup caught by the buddy detector). ADR-0007 keeps CMU_PERI in the bootloader's state with fixed PERI clocks
  (CMU_PERI control moved to M12). Clean branch `a50-input` (worktree `src/m81/clean-kernel`): I2C buses 0/1/3/4/6 +
  defconfig; `patches/` 0001-0048 reproduce tree `aa8bfbcf`. T4 on the phone: all five buses probe, session healthy.
- **Next ticket:** `tasks/M8.2-melfas-touch.md`. The touch controller (0x48 on `i2c@13870000`, now `i2c-3`) NACKs:
  first describe and enable its supply (`tsp_ldo_en`, a GPIO `regulator-fixed` in stock dtbo.3 ~2196), then choose the
  driver (mainline `melfas_mip4`/`mms114` vs Samsung `mss100`), never writing controller firmware.
- **Test base:** test branch `a50-m81-t4-test` (`3ef73d12e`) = I4 test kernel + `a50-input`; build `tools/m81/build_t4.sh`
  (T1 config: I2C + lockup detectors with panic); BOOT `src/m81/boot-t1.img` (Image identical), DT `src/m81/dt-t4.img`.
  Runners need a tmpfs sized for their tools (two static tools are 2.2 MB each).
- **Open owner question (from 2026-11-17):** history rewrite for `ccc4e48`/`f68ca87` identifiers, undecided.

## Earlier handoff (M7 done; superseded)
- **Milestone:** M7 closed (owner accepted Option A, 2026-11-18): DoD met with limits, recorded in `docs/05-plan.md`
  (M7) and `tasks/M7.5-graphics-integration-soak.md`. Evidence: `log/2026-11-18-M7.5-i3-handler-startup.md`.
- **Phone:** stock 4.14.194 (home **192.168.0.171**), post-flight passed, fsck clean 7070/3440640 files. No test active.
- **Next ticket:** `tasks/M8.1-real-i2c.md`: real I2C froze 6.18 in M4.4 (tests 2/3, no log); touch (`melfas,mms_ts`
  0x48 on `i2c@13870000`) depends on it. Start from `log/2026-11-10-M4.4-buses.md` and `docs/08-open-questions.md` #8.
- **Current test base:** I4/S1 images (I0 kernel source on `a50-m75-i0-test` + ADR-0005/0006 runtime,
  `tools/m75/build_i4.sh`/`build_s1.sh`). Clean driver stack: `patches/` 0001-0045 (tree `81fe4953`); the ADR-0005/0006
  hooks live in the runtime (`tools/m75/make_i4_runtime.py`), not in `patches/`.
- **Open owner question (from 2026-11-17):** serial-prefix regex in `ccc4e48` and `androidboot.em.did` in `f68ca87`
  remain in history (redacted in the tree); rewrite or not is undecided.

## Earlier handoff (S1 soak complete; superseded)
- **Active ticket:** M7.5. No test active; phone on stock 4.14.194 (home **192.168.0.171**), post-flight passed, fsck
  clean 7070/3440640 files.
- **S1 (ten-minute soak, I4 image with a 900 s timer):** regressions pass (kbase 12/12, ION 64/32, gralloc/hwcomposer,
  userdata rw); Lomiri and handler same PIDs from READY (52 s) to 720 s with 0 restarts, systemd running/0 failed,
  dma-buf/fds/RSS flat, 0 fault signatures, Mali IRQs active. Light load: idle greeter, no touch (M8).
  Log: `log/2026-11-18-M7.5-i3-handler-startup.md`, sections "S1" and "M7.5 acceptance evaluation".
- **Open for the owner:** accept Lomiri's GLES compositing as S2's "equivalent" of glmark2 (or require a GL client run),
  and accept the light-load soak; then close M7 and write the M8 tickets.
- **Images:** I4 `src/m75/boot-i4.img` (session), S1 `src/m75/boot-s1.img` (900 s timer); DT `src/m73/dt-g1.img`.

## Earlier handoff (I4; superseded)
- **Active ticket:** M7.5. No test active; phone on stock 4.14.194 (home **192.168.0.171**), post-flight passed, fsck
  clean 7064/3440640 files.
- **I4 result:** with ADR-0005 (PulseAudio without the audio HAL) and ADR-0006 (placeholder over `libgsthybris.so`,
  now **accepted**), the telephony handler is active at 42.8 s, Lomiri READY at 48.2 s, session targets active, stable
  to 330 s, systemd `running` with 0 failed units. Log: `log/2026-11-18-M7.5-i3-handler-startup.md`, section "I4".
- **Image:** `tools/m75/build_i4.sh` (I0 kernel + `src/m75/i4-runtime`), BOOT `src/m75/boot-i4.img` `6ee6c0fe…`,
  DT `src/m73/dt-g1.img`.
- **Next action:** the ten-minute UI soak on the I4 image (M7.5 acceptance 2): needs a longer timed-dump window than
  420 s, renderer evidence (Lomiri's GL renderer line, DMA counters), fence/memory sampling, and the M6
  allocator/ION/storage/USB regression checks. Owner says "present, flash <name>" before each flash.
- **Gaps:** `gst-inspect-1.0` is absent on the rootfs; touch is M8; no audio (M10) or hardware codecs (M14).

## Earlier handoff (I2/I3; superseded)
- **Active ticket:** M7.5 remains open; no ten-minute soak or stable normal session yet. **I2 committed as 2fe93af**
  (verified audio deferral and corrected diagnosis), no push. I3 tools/evidence/handoff are uncommitted.
- **I3 result:** original handler has one thread; stock control has four. Startup environment matches stock. No QPA
  plugin/libmirclient appears in early maps; the same-environment 25-second debug copy times out with zero Qt/Mir/
  Wayland output. Both handler bus names were unowned before that copy; its group was terminated/reaped. No original
  service restart or display-backend change. GUI-plugin explanation is unsupported by this run.
- **Concrete blocking lead:** at uptime 295.11, restarted handler **11330** waits in ppoll with direct child **11333**,
  gst-plugin-scanner, six threads/futex wait. Executable return-site candidates and installed-library symbol checks
  identify **libgsthybris -> media_codec_list_count_codecs -> Stagefright codec list -> IOmxStore/HIDL getService**.
  The candidate at plugin offset 0x92d8 is immediately after its call to codec enumeration. Android vendor.media.omx
  is restarting and IOmxStore/default unavailable. This is not a formally unwound backtrace or a tested repair.
- **Other results:** PulseAudio/pactl stay responsive with unchanged ADR-0005. Normal handler/Lomiri still time out.
  Final display **19,760 direct DMA frames**, zero copies/fallbacks/skips/acquire/frame/shadow timeouts; no recorded
  kernel/GPU/SysMMU fault or fence wait. Userdata rw. No acceptance box newly closed from this diagnostic alone.
- **Phone last verified:** normal timed Download **01:18:51**, stock DTB/DTBO/BOOT restore **2026-11-18 01:19:08**,
  baseline **4.14.194** boot **01:19:22**, home **192.168.0.171**, **100% Charging**. Partition post-flight passed;
  fsck clean **7064/3440640 files, 1991215/13745152 blocks**. No test active. Owner presence/USB/Claude idle was
  confirmed for I3; do not reuse it for another flash. Subsequent symbol copies were read-only as phablet.
- **Exact I3 input:** unchanged I2 BOOT **src/m75/boot-i2.img**,
  **53d23d829e6eff7028be0d2478e01171e4f0b7258c87474b9076acbc53457b59**. Same DT **src/m73/dt-g1.img**,
  dee291ace91ab19f9d241d3c7cd42557e109f066ddf0c38eb69a6a7b1f97625c. No kernel/config/DT/ramdisk rebuild.
  I2 frozen **src/m75/i2-as-built/** and runtime **src/m75/i2-runtime/**. Acquisition manifest i3-inputs.json has
  81 hashes/five original snapshots; supplemental source separately hashed in i3-extra-inputs.json. Backup verified
  22cb95a536489c89a738cae3105859c041a15b298c4140c6a1a018883f7bd896. Raw src/m75/i3-raw/, session i3-session/.
- **Evidence:** log/2026-11-18-M7.5-i3-handler-startup.md; reference/m75-integration/i3-results.json,
  i3-stack-sites.txt and i3-symbol-checks.json. Private library copies under src/m75/i3-symbols/ are not published.
  Helper tests pass fd bounds, non-consuming peer query, filtered environment and owned-child timeout cleanup.
- **Kernel unchanged:** shared common clean **a50-usb/4fbb731f5**; isolated **src/m75/runtime-kernel** clean
  **a50-m75-i0-test/6a8742362572bbc2a9c3cca2a16cba0f160e07aa**. Clean graphics c6588dc03 / tree
  81fe4953be31a74851875040fe045b648ec18064 and 45-patch export unchanged; prior G2f/G2g worktrees preserved.
- **Next:** controlled test isolating **libgsthybris during GStreamer discovery**, retaining software plugins and a
  fresh temporary registry; verify normal handler bus names/Lomiri READY before a runtime deferral or soak. Do not
  use a stock registry to pretend hardware codecs work. Any policy deferral needs its scope/removal milestone
  documented; ADR-0005 audio stays unchanged. No next test or policy change has been started. Touch remains M8.

## Earlier handoff (I2 complete; superseded)
- **Active ticket:** M7.5. No test active; phone on stock 4.14.194 (home **192.168.0.171**), post-flight passed, fsck
  clean 7055/3440640 files.
- **I2 (ADR-0005 runtime):** PulseAudio active at 35.8 s with the overlay, but the telephony handler and Lomiri still
  time out. The handler blocks early, before its D-Bus connection (1 thread on 6.18 vs 4 on stock); I1's PulseAudio
  link was wrong. Log section "I2"; ADR-0005 has an update note. Evidence `reference/m75-integration/i2-*` once
  published; raw `src/m75/i2-raw/`.
- **Next action:** I3 = same I2 image, collector-only: handler maps, decoded ppoll fds, unix socket paths, environment,
  manual handler run with Qt/Mir/Wayland debug under a timeout. Owner says "present, flash I3" first.
- Builds: `tools/m75/build_i2.sh` (I0 kernel + `src/m75/i2-runtime`), BOOT `src/m75/boot-i2.img` `53d23d82…`.

## Earlier handoff (I1 complete; ADR-0005 approved; superseded)
- **Active ticket:** M7.5. No test active; phone on stock 4.14.194 since 00:21:21 (home **192.168.0.171**), post-flight
  passed, fsck clean 7058/3440640 files.
- **I1 result:** Android audio HAL `restarting` → PulseAudio blocked in startup (`pactl` hangs) → telephony handler
  never takes its bus name → Lomiri READY too late → stopped after 120 s. Log section "I1"; evidence
  `reference/m75-integration/i1-*`.
- **Decision:** ADR-0005 (owner approved 2026-11-18): per-boot read-only overlay of `/etc/pulse/touch.pa`
  (stock sha256 `04046fa3…`) without the `module-droid-discover` block; no audio on 6.18; removed in M10.
- **Next action:** build I2 = I0 kernel/DT plus the ADR-0005 hook in the embedded runtime (one variable), host-test the
  hash check and overlay content, then flash on "present, flash I2". Expect PulseAudio, the handler and Lomiri to reach
  active; then plan the ten-minute soak.

## Earlier handoff (I0r complete; Claude Code took over from Codex; superseded)
- **Active ticket:** M7.5 (the last open M7 ticket; all four acceptance boxes open). No test active. Phone on stock
  4.14.194 since 16:31:36 (office **192.168.181.225**), post-flight passed, fsck clean 7053/3440640 files.
- **I0r** (identical repeat of I0, owner present): same failure as I0 to the second; no kernel faults. Evidence
  `reference/m75-integration/i0r-*`.
- **Finding:** Lomiri sends READY from a zero-delay timer just before `exec()`, so READY is late because its main thread
  blocks on D-Bus calls to `lomiri-telephony-service-handler`, which never takes its bus name on 6.18. PulseAudio never
  becomes ready on 6.18 either; on stock both are active in under 6 s and Lomiri is ready 4.9 s after start. The
  handler-blocks-on-PulseAudio link is **unverified**. Full analysis and stock-vs-6.18 table:
  `log/2026-11-17-M7.5-integration.md`, section "I0 and I0 repeat".
- **Next action:** I1 = same I0 image (`src/m75/boot-i0.img`, sha256 `9dc35932…`, DT `src/m73/dt-g1.img`), collector
  additions only (handler and PulseAudio journals, per-thread wchan/stack, timed read-only `pactl info`, pending D-Bus
  names). Then choose a repair. No mixer/PulseAudio state changes; owner says "present, flash I1" before the flash.
- **Build from scratch:** `patches/` 0001-0045 reproduce clean tree `81fe4953be31a74851875040fe045b648ec18064`
  (re-verified with `tools/export_patches.sh`, unchanged). Full config `reference/m75-integration/clean.config`; builder
  `tools/m75/build_clean.py`. Test diagnostics for I0 stay in `reference/m75-integration/test-diagnostics.patch`.
- **Kernel branches (local only):** clean `a50-runtime`/`a50-display`/`a50-graphics` in `src/ack-6.18/common` (clean,
  checked out on `a50-usb`); I0 test `a50-m75-i0-test` `6a8742362` in `src/m75/runtime-kernel`.
- **Git:** all G2d-G2h, M7.4, M7.5/I0/I0r work and the 45-patch export committed and pushed in this session.
- **Open owner question:** history still contains a serial prefix in a regex (`ccc4e48`) and `androidboot.em.did` in
  four M6.4 captures (`f68ca87`); both redacted in the current tree. Rewrite history or not is undecided.

## Earlier handoff (I0 complete; repeat prepared; superseded)
- **Active ticket:** M7.5. I0 finished normal timed dump and restored stock DTB/DTBO/BOOT **16:04:35**;
  baseline 4.14.194 boot **16:04:49**, office **192.168.181.225**, **100% Charging**, partition post-flight passed.
  Saved fsck clean **7060/3440640 files, 1990928/13745152 blocks**. No test active. Phone not rechecked since restore.
- **I0 result:** six native + six compat memory cases PASS on consolidated image; owner saw recognizable lock/greeter.
  Lomiri service Type=notify stays activating, then Result=timeout and stop-sigterm. Its user manager is stopped later,
  hits a five-second stop timeout and is killed; this is recorded in kernel-follow, not a spontaneous kernel crash.
  M7.5 is not done; no ten-minute soak. Need to trace real readiness before choosing a repair.
- **Owner requested repeat after interruption:** prepared **tools/m75/run_i0r.sh**, **reference/m75-integration/i0r-inputs.json**,
  raw **src/m75/i0r-raw/**, session **src/m75/i0r-session/**. Same BOOT, DT, config, ramdisk, helpers and collector;
  only capture paths/wrapper differ. Original I0 evidence remains intact. Confirm owner presence/USB/Claude idle for
  this new flash, then fresh pre-flight and run. No repeat boot started yet.
- **Build/source:** clean-stack heads and exact I0 inputs below unchanged. Isolated src/m75/runtime-kernel clean on
  a50-m75-i0-test/6a8742362; shared common clean on a50-usb/4fbb731f5. Clean publication build also completed:
  src/ack-6.18/out/m75-clean/build-results.json; no diagnostic reset code, raw DT/cpio match. It has not been flashed.
- **Git:** outer 48c9ceb unchanged; all prior work/export and current M7.5 work uncommitted. Local clean kernel commits
  exist; 45-patch export reproduces clean tree 81fe4953be31a74851875040fe045b648ec18064. No push.

## Earlier handoff (I0 preparation; superseded)
- **Active ticket:** M7.5 integration. Clean M6/M7 changes committed in the separate kernel repo on new branches:
  a50-runtime **0d910019236c1ccc07f54f0ac9afe51c31d527d6**, a50-display **af07d6ba93ea5545293a9ba563e143066c1240c2**,
  a50-graphics **c6588dc0365dffb18473e832af547787759b3ea3**, clean tree **81fe4953be31a74851875040fe045b648ec18064**.
  **45 exported patches** reproduce that tree exactly. Tests/early-reset code remains separate. Snapshot selector
  correction is on graphics; display branch has the earlier selector requiring DEBUG_KERNEL for optional snapshots.
- **I0 active, not a soak:** owner confirmed present/USB/Claude idle. Flash **15:56:39**; USB SSH verified **15:57:36**,
  6.18.33-a50-diag+ at 10.15.19.82. All six native and compat memory cases pass. Logging-only user-manager log-target
  journal/log-level info setters passed; runtime in-memory change resets on rollback. Collector diagnoses the failed
  unencrypted session target; no config/policy/encryption/authentication repair or ten-minute result claimed.
- **Do not start another boot.** Runner session **43808**, log **src/m75/i0-session/run-session.log**;
  raw **src/m75/i0-raw/**. Standard 420-second timed DSS dump and stock restore/post-flight/fsck are still pending.
  Phone currently on test image; last baseline post-flight before this flash passed (4.14.194, 100% Full).
- **Test source/build:** isolated **src/m75/runtime-kernel**, clean on **a50-m75-i0-test/6a8742362572bbc2a9c3cca2a16cba0f160e07aa**.
  Shared common remains clean **a50-usb/4fbb731f5**; prior G2f/G2g worktrees untouched. Seven regression suites pass,
  including broken controls. Compared with G2g: 337 kbase files identical, 36 display static functions identical with
  diagnostic guards enabled, ION allocation body identical without test logging wrapper. Compiled DTB and cpio identical.
- **Inputs:** **reference/m75-integration/i0-inputs.json**, 72 hashes/11 frozen copies; config delta only explicit
  FB_A50_HANDOVER=y and FB_A50_DIAGNOSTICS=y. Backup hash rechecked 22cb95a536489c89a738cae3105859c041a15b298c4140c6a1a018883f7bd896.
  BOOT **src/m75/boot-i0.img**, SHA **9dc35932904eff7422e4eab6cb63003577627f8391ffa76ae9adf9636d688f52**;
  DT **src/m73/dt-g1.img**, unchanged dee291ace91ab19f9d241d3c7cd42557e109f066ddf0c38eb69a6a7b1f97625c.
  Output **src/ack-6.18/out/m75-i0**, frozen **src/m75/i0-as-built/**. Config aeba3e2b3a05a9ab889d720d0f924ddf5adc0cdeb7aa54e34880cdfd99c07a97;
  Image 3df523e9e5724d7ee8215f7686f9bb7c14053ea7c56b416703e8ac4a960439e9.
- **Investigation:** baseline phablet reads recovered previous .xsession-errors.old and unit journal. Session target
  dependency fails; Lomiri got a signal ~209 s then LightDM session exits ~299 s. Notify/stop timeout hypothesis;
  capture actual service Result before choosing a fix. Working baseline also emits the unencrypted-home warning.
  Root operations approved for current I0 cycle; do not change encryption or extend hardware masks from that warning.
- **Outer repo:** HEAD **48c9ceb** unchanged; prior G2d–G2h/M7.4 plus current docs/tools/45-patch export uncommitted.
  Kernel clean consolidation commits are local only. Log **log/2026-11-17-M7.5-integration.md**. Continue host publication
  preparation while observing I0; then finish restore/evidence before a new boot. M7/M7.5 remain open; touch is M8.

## Earlier handoff (M7.4 decision complete)
- **Latest ticket:** M7.4 conditional G2D port **dropped for the measured normal single-layer greeter/display path**.
  Both stock vendor ABIs tolerate a missing-device initialization query, retaining the Acrylic object; actual G2D
  task execution still fails without the device. Donor source identifies the task/compat ABI. Tested G2g ELF has no
  G2D execution functions (matching symbols are clock data); positive G2f/G2g/G2h display results establish this
  scoped path works without a G2D provider. This is not a universal non-use/fallback claim or G2D hardware validation.
- **Scope/reopen:** complex composition, video/YUV, scaling/rotation, virtual displays and protected content remain
  unverified. Reopen M7.4 if a required workload selects failing G2D/M2M processing or otherwise needs G2D. M7.5 must
  assess required scenes/session stability and soak. Existing startup/phablet-session failure, standalone EGL crash
  and unresponsive touch remain open; touch is M8. M7.3 done for measured paths; M7 overall still open.
- **Evidence:** reference/m74-g2d/decision.md, host-audit.json (34 input hashes, both ABI function locations,
  build/config checks, saved display counters); reproduce with python3 -I tools/m74/audit_g2d.py.
  Proprietary disassembly stays ignored under src/m74/audit/. Session log log/2026-11-17-M7.4-g2d-decision.md.
  Ticket/index and current contract/gap tables updated. No phone access, kernel edit/build or flash this session.
- **Last verified phone (previous G2h session; not rechecked):** stock DTB/DTBO/BOOT restored 2026-11-17 **15:01:33**,
  baseline **4.14.194** boot **15:01:46**, office **192.168.181.225**, **99% Charging**. Partition post-flight passed,
  fsck clean **7051/3440640 files, 1990792/13745152 blocks**. No test left active by G2h. Current live state unverified.
- **Git/artifacts unchanged:** outer **48c9ceb252dd6be6221a70a8cd6c75e32d85d242**, prior G2d–G2h and this audit
  uncommitted; no push. Shared src/ack-6.18/common clean on **a50-usb/4fbb731f5666f9f241aa2abcd0867f15d4f1232e**.
  Isolated src/m73/g2g-kernel remains on **a50-m73-g2g-wip/dce5cdc6e9d1c3cd64f063d5f29e1344e5724756**, only
  drivers/video/fbdev/a50-decon.c dirty; tested tree **ecb4aab84e0af0b68b6fb0aab5c155aaa2574908**. G2f worktree preserved.
  BOOT src/m73/boot-g2g.img **42cbbeb884bab6088a2835697bf8446e3edb025e60bde675ed33bcb4544053ad**;
  DT src/m73/dt-g1.img **dee291ace91ab19f9d241d3c7cd42557e109f066ddf0c38eb69a6a7b1f97625c**.
  Build src/ack-6.18/out/m73-g2g, frozen src/m73/g2g-as-built/; config/cpio unchanged. Further G2h inputs,
  backup verification and restore evidence are in the earlier handoff below.
- **Next:** M7.5 integration: consolidate the tested M6/M7 changes onto the clean stack and re-export patches before
  soak; investigate startup/session failure; then required UI workloads and ten-minute soak with regressions/restore.
  Do not infer successful login from rendered greeter. Reconfirm owner presence/USB/Claude idle before phone root
  operations or a new flash. M7.5 implementation and another boot have not started.

## Earlier handoff (G2h complete)
- **M7.3 done for measured ordinary paths:** G2h final helpers pass six cases each on stock 4.14 and unchanged
  G2g 6.18, native and compat. Allocation/query/map/both sync directions, pending cookies, heap-0 dma-buf import/data/
  exporter-fd lifetime, aligned user-buffer reservation and bounded errors/cleanup pass. Probe jobs disabled;
  real GPU execution/presentation evidence is G2f/G2g. No per-buffer GPU readback or user-import job pinning claim.
- **Latest result:** 19,574 padded DMA frames, zero CPU copies/fallbacks/skips/acquire/frame/shadow timeouts;
  final queue idle/pending zero, 165 counter snapshots. No recorded WARN_ON, GPU/SysMMU fault, fence wait or panic.
  Negative-request driver diagnostics are expected. Source/image/config unchanged; no kernel build this session.
- **Integration limits:** LightDM active and userdata rw at 160/300/330 s; Android RUNNING. At 300 s systemd degraded,
  known audio failure plus two transient greeter/user-manager jobs; at 330 s two failures/one job (identities not
  captured then). Phablet session exits status 1 before greeter; cause unresolved. Owner says greeter appears slowly
  and touch does not respond. PIN/login untested; no stable logged-in desktop claim. Evdev/touchscreen off, input M8.
  Standalone EGL failure, six secure/reserved heaps and fixed-260-MHz/no-DVFS limits remain recorded.
- **Phone last verified:** normal return to Download 15:01:15; stock DTB/DTBO/BOOT restore **2026-11-17 15:01:33**,
  baseline **4.14.194** boot **15:01:46**, office **192.168.181.225**, **99% Charging**. All three partition hashes and
  post-flight passed; saved fsck clean **7051/3440640 files, 1990792/13745152 blocks**. No test active. Owner confirmed
  present/USB/Claude idle for this cycle. No new temporary USB profile created. No further phone work authorized by
  an old presence confirmation; confirm again for a new flash.
- **Git:** outer HEAD **48c9ceb252dd6be6221a70a8cd6c75e32d85d242**; nothing committed/pushed this task. Existing
  G2d/e/f/g and new G2h docs/tools/evidence remain uncommitted. Shared **src/ack-6.18/common** clean on
  **a50-usb/4fbb731f5666f9f241aa2abcd0867f15d4f1232e**. Preserved G2f worktree unchanged. G2g worktree
  **src/m73/g2g-kernel**, branch **a50-m73-g2g-wip**, Git base **dce5cdc6e9d1c3cd64f063d5f29e1344e5724756**,
  still only **drivers/video/fbdev/a50-decon.c** dirty. Exact tested tree **ecb4aab84e0af0b68b6fb0aab5c155aaa2574908**.
- **Artifacts:** reuse **src/m73/boot-g2g.img**, SHA **42cbbeb884bab6088a2835697bf8446e3edb025e60bde675ed33bcb4544053ad**;
  **src/m73/dt-g1.img**, SHA **dee291ace91ab19f9d241d3c7cd42557e109f066ddf0c38eb69a6a7b1f97625c**.
  Build output **src/ack-6.18/out/m73-g2g**, frozen **src/m73/g2g-as-built/**; config/runtime cpio unchanged.
  Backup hash rechecked **22cb95a536489c89a738cae3105859c041a15b298c4140c6a1a018883f7bd896**.
  **reference/m73-gpu/g2h-boot-inputs.json** records 25 hashes/16 frozen copies, verified unchanged.
  Raw **src/m73/g2h-raw/**, published redacted **reference/m73-gpu/g2h-*.txt**; helpers in **src/m73/g2h-session/**.
  Log **log/2026-11-17-M7.3-g2h-memory-abi.md**, results **reference/m73-gpu/g2h-results.json**, recipe **tools/m73/G2h.md**.
- **Next ticket:** **M7.4 conditional G2D requirement decision**, using consumer/source evidence. Then M7.5 startup/
  session integration, consolidation onto clean branches/patch exports and ten-minute soak. M7 overall not complete.
  Do not start another boot or ticket from orientation alone.

## Earlier handoff (G2g completed)
- **Owner clarification (after G2g):** 6.18 eventually reaches the login/greeter screen, startup feels slow,
  and the screen does not respond to touch. PIN entry/authentication was not tested. Prior visible-UI statements
  mean greeter rendering, not a working logged-in desktop. Current config has INPUT_EVDEV and INPUT_TOUCHSCREEN
  unset; input bring-up remains M8. Slow startup/session progression should be tracked during M7.5 integration.
- **Active ticket:** M7.3 remains in progress. **G2g PASS:** real UI buffers (1088x2352, visible 1080x2340) now scan
  directly through IDMA/SysMMU. **19,725 padded DMA frames, zero CPU copies/fallbacks/skips/acquire/frame/shadow
  timeouts**. Late source/image registers match 0x09300440 / 0x09240438, offset zero. Queue pending zero/idle.
  Owner: **"UI looks correct; smoothness unclear"**. Native/compat metadata regression probes pass.
- **Measured rate:** around uptime 100–200, **59.972 completed updates/s** versus G2f CPU-copy **3.022/s** over the
  corresponding window. This is workload-specific presentation throughput, not a general GPU benchmark or a
  claim of subjective smoothness. 175 snapshots, peak pending 2. No recorded GPU/SysMMU faults, fence waits or panic.
- **Runtime/storage:** LightDM active at 100/200/300 s, correct 1080x2340 mode; Android RUNNING. At 300 s systemd
  degraded/zero jobs/one known audio-route failure. Userdata rw at all snapshots. Tight bootfb geometry restoration
  passes the host test; this natural UI run had zero fallback, so restoration was not exercised on the phone.
- **Phone last verified:** stock restore **2026-11-17 13:45:22**, baseline 4.14.194 boot **13:45:36**;
  office **192.168.181.225**, **100% Charging**. DTB/DTBO/BOOT post-flight passed; saved fsck clean
  **7054/3440640 files, 1992243/13745152 blocks**. No test active. Owner present/USB/Claude idle confirmed for G2g.
  The runner deleted its temporary NetworkManager USB profile after restore.
- **Git:** outer HEAD **48c9ceb**; no commits/push. Existing G2d/G2e/tracing/G2f and new G2g work remain uncommitted.
  Shared **src/ack-6.18/common clean on a50-usb/4fbb731f5**. Prior dirty G2f worktree **src/m73/g2b-kernel** is
  unchanged. New **src/m73/g2g-kernel**, dirty on **a50-m73-g2g-wip**, Git base **dce5cdc6e** plus G2f metadata
  and G2g stride changes, only **drivers/video/fbdev/a50-decon.c** modified. Candidate tree
  **ecb4aab84e0af0b68b6fb0aab5c155aaa2574908**. Export **reference/m73-gpu/g2g-padded-stride.patch** applies
  incrementally to tested G2f tree **7253f8a58c52a3aa9c77b6458bd4ce81c28589b4** and reproduces that exact tree.
- **Artifacts:** output **src/ack-6.18/out/m73-g2g**, frozen **src/m73/g2g-as-built/**.
  BOOT **src/m73/boot-g2g.img**, SHA **42cbbeb884bab6088a2835697bf8446e3edb025e60bde675ed33bcb4544053ad**.
  DT **src/m73/dt-g1.img**, SHA **dee291ace91ab19f9d241d3c7cd42557e109f066ddf0c38eb69a6a7b1f97625c**.
  Config/DTB/runtime cpio equal G2f. Backup hash rechecked **22cb95a536489c89a738cae3105859c041a15b298c4140c6a1a018883f7bd896**.
  Exact **33 inputs / 15 snapshots:** **reference/m73-gpu/g2g-boot-inputs.json**, **g2g-scripts/**.
  Log **log/2026-11-17-M7.3-g2g-padded-scanout.md**, results **reference/m73-gpu/g2g-results.json**;
  recipe **tools/m73/G2g.md**. Raw ignored **src/m73/g2g-raw/**; published captures redacted.
- **Next action:** focused kbase allocation/import/query/sync/error-path checks to close M7.3's remaining acceptance
  item. Keep the separate standalone EGL failure explicit. Then M7.4 G2D decision and M7.5 integration/10-minute
  soak; this 420-second test does not complete that soak. Reconfirm owner presence/exclusive access before a new flash.

## Earlier handoff (G2f completed)
- **Active ticket:** M7.3, still in progress. **G2f PASS:** EXYNOS_DISP_INFO now supplies the exact stock metadata;
  native and compat ABI/error/preservation probes pass. Mir reports **1080x2340**, physical **68x147 mm**, ARM/Mali-G72.
  Owner confirmed **recognizable Ubuntu Touch UI** on 6.18. GPU rendering reaches visible presentation through the
  CPU-copy display bridge. This is not direct DMA presentation or M7's completed 10-minute soak.
- **Display evidence:** real UI buffers are **1088x2352**, visible 1080x2340. Fixed-1080-pitch DMA eligibility rejects
  that padding. Late counters: **1019 WIN_CONFIGs, 1019 CPU copies, zero scanned/skipped/acquire/frame timeouts**,
  queue pending zero/idle. 174 snapshots, peak pending 2; ~3 updates/s during active copying (not a GPU benchmark).
  No recorded fence-wait warnings, kernel panics or GPU/SysMMU faults. No standalone graphics clients launched.
- **Runtime/storage:** userdata rw at 100/200/300 s. At 300 s systemd degraded, zero jobs, only known
  a50-audio-route timeout failed. Multi-user and graphical targets active; LightDM remains running. Android RUNNING.
- **Phone last verified:** stock DTB/DTBO/BOOT restore **2026-11-17 13:15:08**, baseline 4.14.194 boot **13:15:23**;
  office **192.168.181.225**, **100% Charging**. Partition post-flight passed; saved fsck clean
  **7045/3440640 files, 1992124/13745152 blocks**. No test active. Owner present/USB/Claude idle confirmed for G2f.
- **Git:** outer remains `48c9ceb`; no commits or push this session. Prior G2d/G2e/tracing and G2f implementation/
  tools/evidence remain uncommitted. Shared `src/ack-6.18/common` clean on **a50-usb/4fbb731f5**.
  Isolated `src/m73/g2b-kernel` dirty on **a50-m73-g2f-wip**, base **dce5cdc6e9d1c3cd64f063d5f29e1344e5724756**,
  only `drivers/video/fbdev/a50-decon.c` changed. Candidate tree **7253f8a58c52a3aa9c77b6458bd4ce81c28589b4**;
  exported **reference/m73-gpu/g2f-display-info.patch** reproduces that tree from G2e.
- **Build/artifacts:** output `src/ack-6.18/out/m73-g2f`, frozen `src/m73/g2f-as-built/`.
  BOOT **src/m73/boot-g2f.img**, SHA **0c60496fdb454f4a84a472d9245184d5bcdc390f8818eac51fa5eddd2f429b2a**.
  DT **src/m73/dt-g1.img**, SHA **dee291ace91ab19f9d241d3c7cd42557e109f066ddf0c38eb69a6a7b1f97625c**.
  Config/DTB/runtime cpio exactly match G2e; backup hash rechecked 22cb95a536489c89a738cae3105859c041a15b298c4140c6a1a018883f7bd896.
  Exact inputs/frozen scripts `reference/m73-gpu/g2f-boot-inputs.json`, `g2f-boot-scripts/`; recipe `tools/m73/G2f.md`.
  Log `log/2026-11-17-M7.3-g2f-metadata-boot.md`; results `reference/m73-gpu/g2f-results.json`.
  Raw ignored `src/m73/g2f-raw/`; published captures redacted. Earlier G2f trace inputs remain historical.
- **Next action:** audit/add direct scanout for the observed padded 1088-pixel stride (G2g), including correct IDMA
  source geometry and restoring boot-framebuffer pitch on fallback. Validate geometry/buffer bounds before boot.
  M7.3 still needs focused kbase allocation/import/query/sync checks; standalone EGL failure and M7 soak remain open.
  Reconfirm owner presence/exclusive access before another flash. Do not start another test from old confirmation.

## Earlier handoff (G2f tracing; before handler implementation)
- **Active ticket:** M7.3, in progress. M7.1/M7.2 done. G2c format translation is committed in outer `48c9ceb`;
  G2d passed direct display/fence tests after unblanking (30 flips, 16.9 ms/frame) and identified rejected heap-0
  gralloc flags 0x48/0x43. G2e has now tested the hint fix successfully. Rendering/Lomiri acceptance remains open.
- **Latest G2f tracing result:** both vendor library ABIs call mandatory `EXYNOS_DISP_INFO` (`0x40f84704`,
  248 bytes) before FBIOGET_VSCREENINFO; a failure returns from hardware-info initialization early. G2e's driver
  lacks that case and returns -ENOTTY. Baseline phablet metadata query succeeds: ver=2, psr=2, chip=9610,
  mres disabled/count 1, first entry `(68,147,0,0,0)`. Version/reserved bytes are preserved by the stock handler.
  All three optional mode queries also return ENOTTY on baseline, with a working library fallback; they need
  no implementation for that path. Trace/log `reference/m73-gpu/g2f-hwc-mode-trace.md`,
  `log/2026-11-17-M7.3-g2f-hwc-trace.md`. No kernel changes/build/flash or compositor restart for this tracing task.
  Rendering remains unverified; a fixed-image boot is still needed.
- **Latest G2e result:** native and compat replay of the gralloc requests passed allocation, full-buffer zeroing,
  mmap/sync/close. Protected/unknown flags and unsupported heap remain rejected. Natural gralloc 0x48 succeeds;
  all six recorded ION failures are deliberate helper negative controls. LightDM/Mir stays active and initializes
  the stock Mali-G72 GL renderer, but reports a **0x0 mode**; Lomiri repeatedly errors "An output ID must be specified".
  Final display counters: 79 WIN_CONFIGs, 76 CPU copies (sampled buffers 16x16), zero scanouts/skips/acquire timeouts,
  pending zero. Zero recorded fence-wait warnings or kernel panics; late frame timeouts zero.
  Owner saw Samsung warning screen with red/green/blue/white bars at the top, no verified recognizable UI/scene.
  GLES exits 134, "failed to create composer client", while Mir is active (contention plausible, unverified).
  EGL still exits 139. Direct-display helper was skipped because LightDM remained active.
  Evidence/result: `log/2026-11-17-M7.3-g2e-ion-hints.md`, `reference/m73-gpu/g2e-results.json`.
- **Baseline control:** fresh restored Mir reports 1080x2340/68x147 mm; G2e Mir reports 0x0/0x0 mm, although the same
  fbdev ioctl gives 1080x2340/68x147 mm on both. Both report pixclock zero; do not infer a missing pixel clock is
  the cause. Test/control captures `reference/m73-gpu/g2e-{fb-mode,baseline-fb-mode,baseline-display}.txt`.
- **Phone last verified:** stock restore completed 2026-11-17 **12:26:40**, baseline 4.14.194 boot **12:26:54**;
  office Wi-Fi **192.168.181.225**, battery 99% Charging at restore. G2f phablet queries confirm baseline still running;
  no new reboot. Stock DTB/DTBO/BOOT post-flight at G2e restore passed; saved fsck clean
  (6630/3440640 files, 1989163/13745152 blocks). No test active. Owner present/USB/Claude idle confirmed for this cycle.
- **Git:** outer HEAD `48c9ceb`; no commits made this session. G2d evidence and G2e preparation/results/tools are
  uncommitted, along with G2f tracing evidence and the metadata reader. Shared kernel `src/ack-6.18/common` clean on `a50-usb/4fbb731f5`.
  Isolated `src/m73/g2b-kernel` clean on `a50-m73-g2e-wip/dce5cdc6e9d1c3cd64f063d5f29e1344e5724756`,
  tree `b632eb2709cbce0cfad645109d94b5ce4ba9b8cb`, parent G2d `596020e39`. No kernel edits this session.
  Source exports: `g2c-format.patch`, `g2d-ion-log.patch`, `g2e-ion-flags.patch` under `reference/m73-gpu/`.
- **Tested artifacts:** BOOT `src/m73/boot-g2e.img`, SHA `9202dbc17d63260bbe593ea5775f1698239041a450277c40b818a70aff4614fc`;
  DT `src/m73/dt-g1.img`, SHA `dee291ace91ab19f9d241d3c7cd42557e109f066ddf0c38eb69a6a7b1f97625c`.
  Config/DTB/cpio unchanged from G2d; frozen `src/m73/g2e-as-built/`; build output `src/ack-6.18/out/m73-g2e`.
  Exact inputs: `reference/m73-gpu/g2e-{inputs,session-inputs,observation-inputs}.json`; frozen `g2e-scripts/`.
  Backup hash rechecked `22cb95a536489c89a738cae3105859c041a15b298c4140c6a1a018883f7bd896`.
  Raw logs ignored in `src/m73/g2e-raw/`; published copies redacted. Recipe `tools/m73/G2e.md`.
- **Next action (G2f metadata fix):** implement only EXYNOS_DISP_INFO, with exact 248-byte native/compat layout,
  stock copy-in/copy-out/error behavior and measured metadata. Preserve caller version/reserved bytes. Validate
  before building, then boot-test HWC2/Mir dimensions and Lomiri. Do not change pixel clocks or implement the
  optional mode queries without new evidence. Reconfirm owner presence/exclusive access before that flash.

## Earlier handoff (G2b; superseded by the resume section above)
- **Active ticket:** `tasks/M7.3-mali-kbase.md`, in progress. M7.1 and M7.2 are done.
  G1b now exposes `/dev/mali0`; native and AArch32 VERSION_CHECK 11.27 and GET_GPUPROPS pass (82 properties each).
  G2 removed the metadata restriction: client `4021_7` queued work but stalled on active fence context 1 (300 warnings),
  then panicked in `kbase_cancel_soft_job()` during cancellation. Rendering/completion remains unverified.
- **Latest G2b result:** cancellation fix survived the GLES timeout; no kernel panic, normal timed dump and clean restore.
  Display context 1 is confirmed as `a50-decon`/`decon_f`. All 1800 buffer updates are single-layer format 2 (RGBA_8888),
  unsupported by the current display path: 1800 skipped, zero CPU copies, zero DMA scanouts. The queue progresses and
  drains to pending zero/1800 completions despite 603 fence-wait warnings. Slow CPU pixel copying is not demonstrated.
  `test_egl` exits 139 (userspace SIGSEGV); `test_glesv2` times out 124. Owner saw black/flicker, no recognizable scene.
  Rendering remains unverified. Log `log/2026-11-17-M7.3-g2b.md`; results `reference/m73-gpu/g2b-results.json`.
  Config/DTB/cpio are identical to G2; full build/link and host regression controls pass.
  BOOT `src/m73/boot-g2b.img`, SHA `56da9fe40fe969fe643ce0e77446ca895a244126722af0cf36b539b9ed27dc42`.
  Exact inputs and frozen scripts: `reference/m73-gpu/g2b-inputs.json`, `g2b-scripts/`. Recipe `tools/m73/G2b.md`.
- **Owner screen observation:** G2 blackened/flickered then returned to baseline UI; G2b also black/flicker only, no scene.
  G2's observation is in `log/2026-11-17-M7.3-g2-observation.md`; G2b now identifies the presentation format gap.
- **Phone:** baseline restored 01:59:18, boot 01:59:33 on 2026-11-17. Home Wi-Fi `192.168.0.171`, kernel 4.14.194,
  battery 100% Charging. Stock DTB/DTBO/BOOT hashes passed; saved fsck clean (6518/3440640 files, 1989376/13745152 blocks).
  No test active. Owner confirmed presence/USB/Claude idle for the completed G2b cycle. Reverify on resumption.
- **Fix:** G1 failed before GPU initialization: legacy raw IORESOURCE_IRQ lookup returned no IRQ 0.
  G1b changes only IRQ acquisition to `platform_get_irq_byname()` and `irq_get_trigger_type()`. Config/DTB/cpio identical.
  The GPU identifies as Mali-G72 r0p1 MP3 at the measured fixed 260 MHz. No DVFS, power-domain switching or secure calls.
- **Diagnostic restriction:** G1/G1b used `mali_kbase.a50_g1_probe_only=1`; G2 removes it. The source defaults to unrestricted
  ioctls without that parameter. Keep this config distinction explicit for future tests.
- **Git handoff:** outer HEAD `dbbc6a8` records G1/G1b. G2 tools/evidence, observation follow-up and completed G2b work are uncommitted.
  Shared kernel is **clean on `a50-usb/4fbb731f5`**; GPU base/G2 source is committed on `a50-m73-g1-wip/c04d5ada5`.
  G2b uses isolated worktree `src/m73/g2b-kernel`, dirty on `a50-m73-g2b-wip/c04d5ada5` (no source commit made).
  Candidate tree `89009e6d9e9170360d724a9e6258c2a917e66389`, exported as `g2b-cancel.patch` and `g2b-display-diagnostics.patch`.
  Build output `src/ack-6.18/out/m73-g2b`; all artifacts frozen under `src/m73/g2b-as-built/`.
  Exact G1b source tree `2c8ab17e16c68ae7a72ed3c814f08d39894e5413`; reconstruct from M6 source using
  `reference/m73-gpu/g1-kernel.patch` then `g1b-irq.patch` (both verified by tree hash).
- **Build/artifacts:** tools/recipe `tools/m73/README.md`; full config `reference/m73-gpu/g1.config`.
  Workspace `src/ack-6.18/out/m73-g1-candidate` reused only after archiving each variant in `src/m73/g1-as-built/` and
  `g1b-as-built/`. G1b BOOT `src/m73/boot-g1b.img`, SHA `1c545ebc84c1daea807dd7dc935aebfb3ae1be6c15d4193d529ba96bc06edd43`.
  DT `src/m73/dt-g1.img`, SHA `dee291ace91ab19f9d241d3c7cd42557e109f066ddf0c38eb69a6a7b1f97625c`.
  Exact manifests/as-run scripts under `reference/m73-gpu/g1*-inputs.json`, `g1*-scripts/`; log `log/2026-11-17-M7.3-g1-kbase.md`.
- **Latest G2 inputs:** `reference/m73-gpu/g2-inputs.json`, config `g2.config`; BOOT `src/m73/boot-g2.img`, SHA
  `bf0934e7f727502e615be471d1fec9c93ab0c83b2b369c72dc3c59a87276e93a`. DTB/cpio unchanged from G1b.
- **Next action:** address observed display format 2 (RGBA_8888) before judging visible rendering. Audit stock ABI-to-DPP
  byte-order translation and geometry/stride, then test known colors and GLES. Source evidence:
  `reference/m73-gpu/g2b-format-analysis.md`. Track the separate EGL userspace SIGSEGV. M7.3 is not done.
  Confirm owner presence/exclusive access before any new phone test.

## Earlier handoff (2026-11-14–16; historical)
- **Connection:** home `192.168.0.171`. Final stock restore completed 2026-11-14 at 02:57:44, baseline boot time
  02:57:58, battery 100% Charging. DTB/DTBO/BOOT post-flight hashes passed; saved baseline fsck clean. No test active.
  Owner confirmed presence, USB connected and Claude Code idle for this completed session; reverify live state on resumption.
- **Milestone:** M6 done, M7.1 done. **M7.2 in progress: D0 ran (2026-11-14, Claude Code)**. The TOP→DISPAUD clock is
  manual-off because of the 6.18 CMU init (range 0x8000, so every gate is forced to manual). D0b (2026-11-16):
  enabling only `gout_cmu_dispaud_disp` ran to the timed dump with no logged fault, but no USB gadget came up and the dump
  window missed the probe lines (`log/2026-11-16-M7.2-d0b-display-clock.md`). D0c (2026-11-16) captured the display state:
  DECON enabled in command mode, TE trigger masked, window 3/IDMA0 reading `0xca000000`, DSI configured, DPU SysMMU
  clock off (`log/2026-11-16-M7.2-d0c-display-state.md`). **D1 PASS (2026-11-16):**
  first 6.18 frame on the panel; the owner saw red/green/blue/white bands, FRAME_COUNT 3→9, format a8r8g8b8
  (`log/2026-11-16-M7.2-d1-first-frame.md`, kernel `a50-m72-d1-test` `3a9d3da33`). **D2a PASS (2026-11-16):**
  the `a50-decon` fbdev driver (kernel `a50-m72-d2a2-test` `cd08e9304`, DT `src/m72/dt-d2.img`) gives `/dev/fb0` with
  frames on pan and 60 Hz TE vsync; the owner saw the test pattern. It needed a 9610 TOP pinctrl GPIO-interrupt fix
  (bound for the clean stack). `log/2026-11-16-M7.2-d2a-fbdev-driver.md`. **D2b PASS:** `S3CFB_WIN_CONFIG` with stock
  fences works (kernel `a50-m72-d2b-test` `b7e58452f`, CPU-copy bridge, ~300 ms/frame;
  `log/2026-11-16-M7.2-d2b-win-config.md`). **D3a2 PASS:** display
  DMA goes through the DPU SysMMU with translation on and a boot-framebuffer identity map (kernel `a50-m72-d3a2-test`
  `b22b17c94`, DT `src/m72/dt-d3a.img`; `log/2026-11-16-M7.2-d3a-sysmmu-attach.md`). **D3b PASS:** WIN_CONFIG
  buffers are scanned out by DMA through the SysMMU at 60 Hz (kernel `a50-m72-d3b-test` `97c03597f`;
  `log/2026-11-16-M7.2-d3b-dma-scanout.md`). **D4a PASS; M7.2 DONE**
  (2026-11-16): blank/unblank via DCS sleep commands; acceptance in `log/2026-11-16-M7.2-d4a-blank-and-close.md`. Latest
  display kernel `a50-m72-d4a-test` `6c1151fb6`, DT `src/m72/dt-d3a.img`. Limits: handover design, single-window
  scanout, test branches. **M7.3 started:** G0b
  read the GPU: Mali-G72 r0p1, 3 cores, PLL_G3D fixed at 260 MHz, register path clocked
  (`log/2026-11-16-M7.3-g0-gpu-probe.md`, kernel `a50-m73-g0b-test` `88ece9a15`). Next: G1, the kbase r26p0 port. Confirm owner presence before every flash. Office network: phone `192.168.181.225`. Log `log/2026-11-14-M7.2-d0-display-probe.md`; kernel test branch `a50-m72-d0-test`
  (`e5b86c629`). Phone restored, post-flight passed, fsck clean. The warning screen is normal during 6.18 boots: don't
  key-recover inside the runner window. M7.3 may start in parallel with G0 (read-only GPU ID probe; check the TOP G3D
  gate first). M7.1 audit and boot ladder:
  `log/2026-11-14-M7.1-display-gpu-audit.md`. Display needs neither M4.4 nor M4.3 (panel power is GPIO-only; S2MPB03
  feeds cameras). The composer already starts on simplefb, so check ioctls and the panel, not the process.
  Vendor display libraries read as phablet (no root) into ignored `src/m71/vendor/` (proprietary; never commit).
  M6.4 session log: `log/2026-11-14-M6.4-runtime.md`.
- **Final M6 result:** test 7 Android RUNNING, normal `sys.boot_completed=1`, real graphics allocator guest PID 133
  running and registered over HIDL. Both 64/32-bit ION replays passed as UID 1000/GID 1003, 64 captured allocations and
  boundary/lifetime checks, zero exported buffers afterward. All raw block open modes and mknod denied by the guest
  device policy, with baseline negative control. USB root SSH retained; vendor ro/norecovery; EFS/CPEFS unmounted;
  userdata rw and guard range intact. All seven stock restores and saved fsck checks passed.
- **Runtime fix:** stock TEEGRIS post-fs waits for an unported daemon before HAL startup. A hash-checked, read-only,
  per-boot RC bind defers that action. Vendor contents are unchanged; no TEE readiness or secure storage is fabricated.
  Tools `tools/m64/`; exact tested scripts/manifests and result summary under `reference/m64-runtime/`.
- **Masks:** all four M5 HAL masks are removed. Multi-user reached at 212.21 s; late systemd state degraded with zero jobs.
  Rild/ofono settled; bluebinder still retries, audio-route times out and LightDM fails, without blocking multi-user.
  Hardware Bluetooth/audio/modem/display are not established. Three diagnostic masks remain: repowerd.service,
  a50-enable-autosuspend.service, sleep.target. Their automatic-suspend paths are unvalidated; owner approved keeping
  them until M12, whose DoD removes them (2026-11-14; owner rules below).
- **Final test inputs:** source `a50-m63-sysmmu-test/bd3fe49b2d2c3b0b04be490b3440d38d806949a3`, unchanged during M6.4.
  BOOT `src/m64/runtime7/boot.img`, SHA `28fb0f6bdf887ea59d2d431465d5be8c721a7c3cf2274fa4a07ae1e92ad9c680`.
  Config/Image/cpio frozen under `src/m64/runtime7/as-built/`; workspace `out/m64-runtime2` was reused after archiving.
  DT `src/m63/dt-sysmmu.img`, SHA `8072be7a4f3f7e588b5c547599784d2d88499c46acbbcfdd2463c1d279baf36d`.
  Manifest `reference/m64-runtime/runtime7-inputs.json`. All overrides live in /run; timed diagnostic window 420 seconds.
- **Remaining limits:** six reserved/secure heaps and TEE/security HALs unsupported; legacy Android cgroup profiles still
  emit setup warnings despite native v2. Scheduling/QoS, real IOMMU translation/DMA, GPU and display remain unvalidated.
  Do not infer their success from the allocator process or CPU ION replay.
- **Git handoff:** this publication checkpoint includes M6.2 wakelock, M6.3, M6.4 and the next M7 tickets
  (outer starting HEAD `a829080`). Kernel checkout remains clean on `a50-usb/4fbb731f5`; production branches unchanged.
- **Build from a clone:** `python3 -I tools/reproduce_m6.py --jobs 16`; instructions in `reproduce/m6/README.md`.
  Complete diagnostic source/config exported separately from clean `patches/`. Pinned public donor/toolchains replace
  private workspace dependencies. Fresh isolated build passed, reproducing the tested source tree, cpio and raw DTB;
  Image/BOOT hashes depend on the embedded config's absolute initramfs path. Publication evidence:
  `log/2026-11-14-publish-m6.md`, `reference/m6-reproduce/`. No phone operations during publication.
- **M6.3 source history:** `log/2026-11-12-M6.3-ion-design.md` maps all seven baseline heaps. A live allocator payload capture
  found 32 successful heap-0 allocations. Source `a50-m63-ion-test/33c851162` adds a native DMA-heap-backed ION frontend
  for that measured subset. Native and AArch32 replay/boundary/lifetime tests passed over USB. All four boots restored stock
  and passed post-flight/fsck. The final native SysMMU provider bound and reported version 7.2. No DMA master is attached.
  Test log `log/2026-11-12-M6.3-ion-tests.md`, evidence `reference/m63-ion/`; included in this publication checkpoint.
- **M6.3 SysMMU history:** `log/2026-11-12-M6.3-sysmmu.md`. Config control with the old DT and provider candidate with the new DT
  passed; both used source `a50-m63-sysmmu-test/bd3fe49b2`, config `src/ack-6.18/out/m63-sysmmu/.config`.
  BOOT `src/m63/boot-sysmmu.img`, SHA `de28abe867bf95c65e89fc3fd5a7369ed64f899f31cf1d5a466af9fa12c92d90`;
  provider DT `src/m63/dt-sysmmu.img`, SHA `8072be7a4f3f7e588b5c547599784d2d88499c46acbbcfdd2463c1d279baf36d`.
  Full inputs in `reference/m63-sysmmu/inputs.json`. Seven replay-helper runs across four boots passed 224 captured allocations,
  with zero exported buffers afterward; same four expected failed units, guard intact and userdata rw throughout.
- **M6.3 limits:** only heap 0 is implemented and advertised. The six reserved/secure heaps remain unsupported. M6.4 verified
  the real service running/registered and the measured heap-0 replay in the guest. DPU provider probing is verified;
  IOVA/page tables, real DMA, other controllers, secure access and suspend/resume remain untested for consumer milestones.
- **Wakelock boot log:** `log/2026-11-12-M6.2-wakelock.md`. Control and PM candidate passed. The native wakelock interface
  passed acquire, release and timeout. Binder's Halium device paths, ashmem and sync also passed. All eight CPUs were online.
  Guard and userdata stayed healthy, and stock restore plus saved baseline fsck passed after both boots.
  Same kernel source `a50-m62-ashmem-test/078d5dbf1`. Final config `src/ack-6.18/out/m62-wakelock/.config`.
  Image `src/m62/boot-wakelock.img` SHA `2aa56e2dc70986d4c28b5c28f4047b1697dac9a5482362fe959ff3266cc94794`.
  Inputs/config deltas/evidence are in `reference/m62-wakelock/`. Recorded outer base `a829080`; results/tools checkpointed.
- **Diagnostic power setup:** both wakelock builds add runtime masks for `repowerd.service`, `a50-enable-autosuspend.service`
  and `sleep.target` to the existing M6.2 test masks. Kernel autosleep and hibernation are disabled. M6.4 reviewed and retained
  these three masks; approved until M12 (2026-11-14). Suspend integration remains M12.
- **Sync boot log:** `log/2026-11-11-M6.2-sync.md`. Two software fences merged and became ready only after both signaled.
  Binder and ashmem passed again over USB root SSH. The guard passed, userdata stayed rw and baseline restore/fsck passed.
  Same kernel source as ashmem. Image `src/m62/boot-sync.img` SHA `4c77d2dc31979bf31d95f130af04589ccbc1426f9c033254ccc45c88cb9f6583`.
  Inputs, config delta and live evidence are in `reference/m62-sync/`.
- **Ashmem boot log:** `log/2026-11-11-M6.2-ashmem.md`. Native `/dev/ashmem` passed the AArch64 size ioctl and shared mmap
  test, and all three Binder contexts still returned protocol 8 over USB root SSH. Guard passed, userdata stayed rw, and
  post-flight and saved baseline fsck passed. Test source `a50-m62-ashmem-test/078d5dbf1` includes two ACK Rust config fixes.
  Image `src/m62/boot-ashmem.img` SHA `287f3ca0c02078a8891f9d24f462878ba1196105c7438d05873d867f1fe3b20a`.
  Exact config delta, input hashes, patches and live evidence are in `reference/m62-ashmem/`.
- **BinderFS boot log:** `log/2026-11-11-M6.2-binderfs.md`. Both boots reached USB root SSH on 6.18 with Android `STOPPED`
  and userdata rw. Control mount failed as expected. Candidate exposed all three contexts with `BINDER_VERSION=8` using
  a temporary executable tmpfs because `/run` is noexec. Both dumps show one UNMAP refusal and the same seven failed units.
  Stock restore, pre-flight and saved baseline fsck passed after both boots.
- **M6.2 artifacts:** BinderFS control and candidate built from `a50-m62-binder-test/e8a5a7fea`.
  The two-line tracepoint export guard fixes the Binder candidate build with PM sleep disabled. Guard/sense tests passed.
  Both images use the same partition-unit mask, M5.4 initramfs and build version. Full inputs in `reference/m62-binderfs/inputs.json`.
  Control `src/m62/boot-binder-control.img` SHA `bd23da74daedcadf12fbb351175870708c55fadf166a0e6bba3be9ab1e7c913f`.
  Candidate `src/m62/boot-binder.img` SHA `800d2b36756127f4c979030977ed506c85d3ae3a27e69a24bd6158a32503749b`.
  Outer test preparation started from `0ebaf48`. The checkpoint includes the M6.1 audit and M6.2 evidence through sync.
- **M6.1 audit:** `log/2026-11-11-M6.1-android-runtime-abi-audit.md`. Host audit of the tested config, archived Android 11
  rootfs and vendor traces. EFS write denial confirmed. Missing BinderFS likely accounts for the Android mount-unit exit;
  exact exit command still unverified. Legacy cgroup profiles are present and runtime compatibility is pending M6.4.
  Outer audit base `0ebaf48`. No M6 code, build or phone operations during M6.1.
- **M5.4 boot log:** `log/2026-11-10-M5.4-usb-ssh.md`. M5.4 root SSH verified twice over USB on 6.18.33-a50-diag+, with trusted
  baseline host key and route-to-phone explicitly using USB enp6s0f4u1. Final endpoint 10.15.19.82:22, host DHCP 10.15.19.5.
  lxc-info android STOPPED (expected until M6); systemd settled degraded with zero jobs and the seven known hardware failures.
- **Fix:** added NETDEVICES to tools/m51 Halium prerequisites. Without it, SO_BINDTODEVICE returns ENOPROTOOPT and packaged
  udhcpd fails even though USB RNDIS itself works. Test 2 verifies udhcpd active/running and DHCP OFFER/ACK, no new failed units.
  Full olddefconfig delta archived (new network menus and PPS/PTP defaults included); no UFS guard/cmdline/USB function changes.
- **USB method:** generated Halium /init creates only /run/usb-moded/99-a50-m54.conf with USB_MODED_ARGS="-f -r" before the
  original handoff. Packaged fallback/rescue selects RNDIS developer mode despite missing charger detection/charging functions.
  No persistent rootfs/vendor/auth changes. Main root SSH port 22 used; host needed no temporary profile from the watcher.
- **Operational limits:** automatic cable/role detection, other modes and legacy usb-tethering/dual DHCP ownership remain M12;
  evidence and follow-up in docs/08-open-questions.md. Both DHCP helpers run, but tested lease came from packaged Busybox udhcpd.
- **Config checkpoint:** current checker reports 89 differences, exactly the same red CONFIG diagnostics as accepted M5.1 modern
  config. Classification/replacements documented; broader checker/controller/BPF_JIT/KCMP review remains deferred by owner.
- **Source/artifacts:** M5.4 preparation 8434c1a; NETDEVICES fix/first SSH proof b18a792. Result evidence accompanies this update.
  Final image `src/m54/boot-m54-netdevices.img`, SHA eb86ac8c5228c5d0182590dc7bf74bf6e25f1598e12da4e952c660657a4ed9a4.
  Inputs/checks/SSH/DHCP/dumps under reference/m54-usb-ssh/. Kernel source is committed a50-m54-test/f0618ab59; no source edits.
- **Guard:** clean a50-userdata/c7bde3fe3, included in test source. WRITE(10/16) policy denials report DATA_PROTECT; other denied
  operations ILLEGAL_REQUEST. One UNMAP refusal, no WRITE(6)/FUA fallback or userdata errors; userdata rw at all snapshots.
- **Checkout:** kernel clean on a50-usb/4fbb731f5. To reproduce M5 USB access, use a50-m54-test and the M5.4 build recipe below.
- **Next action:** M7.1 saved-evidence display/GPU ABI audit and implementation design. Start from the final M6 source,
  config and runtime setup above. Preserve USB/storage and the unmasked M5 HAL units; identify real power/I2C prerequisites
  before hardware enablement. Record new heap or DMA requirements when observed.

## State of the phone (verified after M6.4 test 7, 2026-11-14)
Baseline BOOT `7d5855efd34e01f09659c7d47ecb0773c30f2acc7443ee87181a0536804086c5`, stock DTB/DTBO verified by post-flight.
Home IP **192.168.0.171**, root SSH verified, kernel 4.14.194, baseline boot time 2026-11-14 02:57:58,
battery 100% Charging. Restore completed 02:57:44. Saved baseline init fsck clean: 6321/3440640 files,
1995384/13745152 blocks, no repairs. Evidence `reference/m64-runtime/runtime7-run.txt` and `runtime7-baseline-fsck.txt`.
No test active. M6.4 overrides/masks were runtime-only. Recheck the actual phone before future operations.
Userdata retains the M5.2 scratch file. Read-only backup (2026-11-10 before writes):
`../a50-ubuntu-img-backup/ubuntu.img-2026-11-10`, sha256
`22cb95a536489c89a738cae3105859c041a15b298c4140c6a1a018883f7bd896`; rechecked 2026-11-14. Restore: docs/02-baseline.md.

## Kernel tree `src/ack-6.18/common` (not pushed; patches are exported to `reference/m*/`)
Checkout: `a50-usb` (clean). Check it before any build: builds check out a test branch and return to `a50-usb`.
- Portable final M6 diagnostic snapshot: `reproduce/m6/`; exact base-to-test tree export, config, toolchain/input locks.
  Its independent build workspace does not switch this shared checkout. This is separate from the clean driver export.
- Clean driver stack: `a50-dt -> a50-clk -> a50-pinctrl -> a50-ufs -> a50-usb -> a50-acpm -> a50-pmic -> a50-thermal -> a50-core`
  (`364673845`, M4 done) `-> a50-userdata` (`c7bde3fe3`, write allow-list + corrected denial sense split).
- `patches/` is the public export of the clean stack (base `d9a614fed`, 35 patches, ends at `a50-userdata`). After any
  change to a clean branch, run `tools/export_patches.sh` (it checks the series reproduces the branch) and commit `patches/`.
- `a50-diag` (`88040ffc9`, v8: DSS readout, panic dump, sync before the timed dump): diagnostics, do not merge into clean branches.
- `a50-bus` (on `a50-pmic`): I2C/PWM/keys DT. **Do not boot with its I2C nodes enabled: it freezes the phone.**
- Test branches, do not merge: `a50-m36-*`, `a50-m37-test`, `a50-m42-test` to `a50-m46-test*`, `a50-m48-test`, `a50-m52-test` (m48 + userdata),
  `a50-m53-test` (m52 + diag v8); a50-m53-3/4 historical broad sense; a50-m53-split/5 and a50-m54-test `f0618ab59` corrected split.
- `a50-m62-binder-test` (`e8a5a7fea`) extends M5.4 with the PM tracepoint export guard. Patch under `reference/m62-binderfs/`.
- `a50-m62-ashmem-test` (`078d5dbf1`) extends the Binder test branch with Rust KABI-field and DMA-BUF config guards.
  Patches under `reference/m62-ashmem/`.
- `a50-m63-ion-test` (`33c851162603f15d9d01baa4b7fba27cf19b7126`) extends that source with the native DMA-heap-backed
  legacy ION frontend and Samsung tracking hints. Native/compat builds use `out/m63-ion` and `out/m63-ion-compat`.
- `a50-m63-sysmmu-test` (`bd3fe49b2d2c3b0b04be490b3440d38d806949a3`) adds the isolated DPU provider DTS.
  Final test config/image under `src/ack-6.18/out/m63-sysmmu`; BOOT `src/m63/boot-sysmmu.img`, DT `src/m63/dt-sysmmu.img`.
  Both M6.3 source changes are actual commits; patches and full input manifests are under `reference/m63-ion/` and
  `reference/m63-sysmmu/`. Clean production branches are unchanged; do not merge diagnostic test branches into them.

## Build and test loop
- For the working M5.4 USB access image, run `python3 -I tools/m54/make_force_init.py` to regenerate init/list.
- Build (M5.4 form), from the outer repo with the kernel on the test branch:
  `A50_HALIUM=1 A50_DIAG=1 A50_DIAG_DUMP_DSS=1 A50_DIAG_DUMP_AFTER=240 A50_INITRAMFS_LIST=$PWD/src/m54/embed-force.list.in
  A50_CMDLINE_APPEND="clk_ignore_unused printk.devkmsg=on systemd.log_target=kmsg systemd.journald.forward_to_kmsg=1 systemd.show_status=1 systemd.mask=rild.service systemd.mask=ofono.service systemd.mask=bluebinder.service systemd.mask=a50-audio-route.service"
  A50_CONFIG="<M3.7 base flags> $(tr '\n' ' ' < tools/m52/userdata.flags)" tools/m22_build.sh src/ack-6.18/out/<name>`;
  the base flags are in `log/2026-11-10-M3.7-halium-initramfs.md`. Pack: `tools/m22_pack.sh IMAGE OUT.img`.
- `A50_HALIUM=1` applies `tools/m51/halium.flags`; `rdinit=/a50/init` in `A50_CMDLINE_APPEND` runs our diagnostic init instead of
  Halium's (`A50_INIT=tools/m48/init`, `tools/m52/init-write`, ...). S-Boot drops the boot.img cmdline: `CONFIG_CMDLINE` is what counts.
- Test: `DT_IMG=src/m48/dt.img tools/m32_run_test.sh IMG OUT_DUMP PHONE_IP WAIT_S`: pre-flight, flash our DT+BOOT, 6.18 dumps its
  log and returns to Download mode, rollback to stock DT + baseline BOOT, read the dump, pre-flight again.
- Readout when a boot sticks: telnet `192.168.2.15` over USB RNDIS (our init, or Halium's panic handler); `tools/m37/telnet_test.py`.
- Guard: any UFS-enabled kernel must carry `A50_UFS_SAFE` (the build script refuses otherwise). Writes are allowed only inside
  userdata, LUN 0 blocks `0x1c8700-0xee42ff` (`tools/m52/userdata.flags`); host test `tools/m52/guard_unittest.py`.
- Host: USB-C cable only. udev rule `99-a50-acm.rules`, NetworkManager profile `a50-rndis` (192.168.2.1). Host sudo is run by
  the owner in a local terminal; verify its effect with a real conditional before flashing.
- A failed Heimdall handshake leaves Download mode stuck; a replug does not clear it, the key combo does (`docs/06-workflow.md`).

## Owner rules and decisions in force
- Prefer 6.18-native mechanisms over 4.14-era or legacy ones (nftables, `CONFIG_LSM`, cgroup v2, mainline drivers) (2026-11-10).
- Take the shortest route to the ticket's acceptance; record side questions in `docs/08-open-questions.md` instead of chasing them.
- Do not send requests on ACPM channel 7 (thermal): it stalls the firmware for the boot. Do not pursue loading ACPM firmware plugins.
- Do not change mixer or PulseAudio state on the phone. Never commit device identifiers (check `grep -c 'R28[M]'` (phone serial prefix) before commit and push).
- M5 checker goal reworded (2026-11-10): every checker option that exists in 6.18 is set or replaced by its 6.18-native mechanism,
  the rest listed with reasons. To revisit later.
- M5 runtime masks are temporary (2026-11-10): M6.4 boots once without them and records what still blocks; bluebinder is
  removed in M9, a50-audio-route in M10, rild/ofono in M11 (each milestone's DoD in `docs/05-plan.md`).
  M6.4 removed all four. Power masks approved (2026-11-14): repowerd.service, a50-enable-autosuspend.service and sleep.target
  stay masked per boot until suspend is validated; removed in M12 (M11's gate covers only the M5 HAL masks).
- TEEGRIS deferral approved (2026-11-14): `docs/decisions/ADR-0004-defer-teegris-runtime.md`. Per-boot, hash-checked, read-only
  overlay of `teegris_v3.rc` only; security HALs/DRM/secure heaps stay unsupported. Any other vendor-file overlay needs its own ADR.
- Flashing (2026-11-14): Heimdall flashes BOOT, DTB and DTBO; DTB/DTBO only through `tools/m32_run_test.sh` (or a wrapper),
  which restores stock in the same cycle. No per-test approval needed beyond rule 7 (owner present). CLAUDE.md rule 3.

## Done (details in each log; index `tasks/README.md`)
- **M0** baseline locked and measured; **M1** reproducible builds, vendor ABI captured; **M2** first light on 6.18.
- **M3** storage + USB: our DT, readout at any time, clocks, pinctrl, read-only UFS with the guard, USB gadget (ACM/RNDIS),
  Halium ramdisk embedded in the kernel (a boot.img ramdisk does not reach 6.18), telnet over USB. Caveat: our init, not Halium's.
- **M4** core SoC on `a50-core`: 8 CPUs, ACPM, 35 S2MPU09 regulators (read-only), power domains (read-only), thermal (4 zones).
- **M5.1** Halium/UT config via `A50_HALIUM=1`, modern-first. **M5.2** `ubuntu.img` backed up; 6.18 writes inside userdata only,
  scratch file read back on the baseline, `e2fsck -n` clean before and after.
- **M5.3** Halium init boots ubuntu.img to multi-user/degraded with approved runtime HAL masks.
- **M5.4 / M5** USB RNDIS root SSH verified; packaged DHCP fixed by NETDEVICES, M5 DoD evaluated with accepted exceptions and clean restore.
- **M6.1** Android runtime and ABI audit complete with BinderFS first-test plan.
- **M6.2** Native BinderFS, Rust ashmem, sync fences and userspace wakelocks verified with diagnostic power-service masks.
- **M6.3** Measured heap-0 legacy ION ABI on native DMA heaps, native/compat replay and lifetime checks; native DPU SysMMU
  v7.2 provider probe. Other six heaps and actual device DMA remain explicit limits; runtime validated in M6.4.

- **M6.4 / M6** Normal Android boot property 1, real allocator/HIDL registration and guest 64/32-bit ION replay verified.
  Protected storage and USB retained; all four M5 HAL masks removed; runtime TEEGRIS deferral and three PM masks explicit.
  Final stock restore/fsck clean. M7 tickets written; M7.1 next.

## Deferred, to work again
- M4.4 real I2C (freezes 6.18; plan in the ticket; needed before M7/M8). Blocks M4.3 S2MPB03, keys, PL330.
- M4.7 CPU frequency (dropped from M4; route without the firmware plugin in the ticket).
- M5.1 checker goal (see above). M0.5 microphone (UT-image session).
- Open questions (ramdisk delivery, one-off hang, I2C freeze, ...): `docs/08-open-questions.md`.

## Open baseline defects (found in M0.2, still valid)
1. **Audio**: speaker fixed (userspace config, `docs/02-baseline.md` restore step 5). **Microphone captures no voice**; call uplink
   fails the same way. Tracked in `tasks/M0.5-mic-capture-defect.md`.
2. **Suspend**: ~20% of attempts fail (214 ok / 52 fail).
3. GPS: HAL runs, no fix yet (open-sky test pending).
