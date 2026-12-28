# 11 — Feature parity register: stock 4.14 vs 6.18

Owner decision (2026-12-05): **the 6.18 kernel must be equal to or better than the stock 4.14 kernel for every feature
that works on stock.** This register is the checklist for S10/S11. Historical milestone closures and approval of
temporary workarounds leave the corresponding parity checks open. Close each stock behavior with comparable
evidence on both kernels. Use M15.1 to establish uncertain stock behavior and M18.2 to verify the final image.
[Project goal](00-goal.md) · [Deferred limitations](#f-accepted-limitations-and-follow-up) · [Code review](13-code-review.md).

Legend: ✅ works · ❌ does not work · ⚠️ works with a gap · ? not verified · — not applicable

## A. Already equal or better on 6.18

| Feature | Stock 4.14 | 6.18 now | Evidence |
|---|---|---|---|
| Lomiri UI, GLES through Mali/HWC (S2) | ✅ | ✅ (GPU speed gap: see B) | `log/2026-11-18-M7.5-i3-handler-startup.md` |
| Touch, power/volume keys (S3) | ✅ | ✅ | `log/2026-11-19-M8.5-input-integration.md` |
| Power-key blanking via repowerd, touch power-down on blank | ✅ | ✅ | `log/2026-12-03-m12.6-blanking.md` |
| Brightness control | ✅ | ✅ (0-255; HBM >255 not tuned) | M12.6 |
| Vibrator | ✅ | ✅ | M8.4 |
| Wi-Fi association, SSH over Wi-Fi (S4) | ✅ 2.4 GHz only | **better**: 5 GHz associates | M9.3, M11.4 S7w, `02-baseline.md` known issue 1 |
| Factory Wi-Fi/BT addresses | ✅ | ✅ (ADR-0009) | M9.4 |
| Bluetooth pairing + A2DP (S8) | ✅ | ✅ | M9.4, C7 `log/2026-12-01-post-M11-c7-a2dp.md` |
| USB RNDIS SSH (S5) | ⚠️ needs the `-f` override; laptop seen as charger (UD7) | **better**: no override, laptop = USB | `log/2026-12-03-m12.5-usb-modes.md` |
| Speaker (S6) | ✅ | ✅ | M10.4 C6 |
| Earpiece | ✅ | ✅ | M10.3 B2h2 |
| Microphone (S6) | ❌ hiss, no voice (UD2) | **better**: real capture | M10.4 C6 |
| LTE, calls, SMS (S7) | ✅ (uplink ❌, UD2) | ✅ (uplink: see C) | M11.3, M11.4 |
| Battery % and basic charging (S9 part) | ✅ | ✅ basic operation; charge-policy and matched measurements in L16 | [M12.4](../tasks/M12.4-battery-charger-fuelgauge.md) |
| Thermal zones | ✅ | ✅ readable (throttling: see B) | M4.6 |
| Audio-DSP fault storm | ⚠️ (4.14 behaviour not characterised) | contained (ADR-0013) | M12.1 |
| Userspace blockers caused by 4.14 (`openat2`, `orphan_file`) | ❌ | **better** | `09-ut-blockers.md` UB2/UP3 |

## B. Gaps — 6.18 is worse than stock today

| # | Feature | Stock 4.14 | 6.18 now | Ticket |
|---|---|---|---|---|
| G1 | Wi-Fi autoconnect and WPA3/SAE | ✅ | ⚠️ SAE was restored only in the M12 build line (`m1210c`); every m14-m16 build, m16q included, has `CONFIG_SCSC_WLAN_SAE_CONFIG` off again (review M9-R2, 2026-12-25). Re-enabled in the review image `rvb`. **2026-12-28:** office Wi-Fi reconnects by itself; WPA3 is offered since `rzc`. **2026-12-29, `rzu`: joins a real WPA2+WPA3 access point with SAE**, traffic works; before it every WPA3 join was refused (driver did not know the version value of wpa_supplicant 2.11). | [M12.10](../tasks/M12.10-wifi-regression.md) |
| G2 | System suspend (S9: 10 cycles) | 4.1 % failed in M12.2 | ❌ **known issue KI-01, parked 2026-12-28.** 2026-12-27: the phone enters deep sleep since rxu, but wake-up does not work (rxu woke once and crashed, rxv and rxx stayed dark). Before: `m13s17` returned immediately from the firmware call. Deep `mem`, RTC alarm and wake validation remain open beyond the interim release. | [M13.6 comparison](../log/2026-12-07-m13.6-deep-suspend.md#m13s17-result), M13.2, M13.6, M13.7 |
| G3 | Deep idle C2/C3, screen-off drain | ✅ | ⚠️ C2 works on all cores and A73 C3 powered down the cluster in diagnostics. Awake screen-off samples averaged ~90 mA with C3 vs ~72 mA on stock. The interim build integrates A73 C3. **2026-12-28, `rzb`:** the UFS storage sleeps now; median 85 mA with the screen off (160-230 before), stock ~72. | [M13.5 C3 test and drain comparison](../log/2026-12-05-m13.5-c3a.md), M13.5, M13.8 |
| G4 | Automatic suspend (`sleep.target`, autosuspend unmasked) | ✅ | ❌ masked, KI-01 | M13.8 |
| G5 | CPU frequency scaling | ✅ `energy_adaptive`, LITTLE 1.742 GHz / big 2.314 GHz | ✅ `m143d` corrected the CPU OPP units and restored hardware DVFS. All 28 stock OPPs and EM entries match, both clusters applied PMU-verified requests early and late, and the short SHA-256 tests are 4.4–6.7% above stock. Sustained and thermal parity remain under M14.4. | [M14.4](../tasks/M14.4-performance-parity.md#m143d-verification-and-remaining-parity) |
| G6 | Thermal throttling through DVFS | ✅ | ✅ `m142j` applied and released five emulated caps; `m142l` captured the A73 physical trip. With the OPP Hz fix the stock cooling limits act for real: PASSIVE trip at 80.9 C -> cdev state 3 -> 2080 MHz, release 75.8 C (stock 80 C / 2080 MHz / 76 C). `power_allocator` was evaluated and not adopted (it pins A73 at 2080 MHz with our dynamic-only EM); `step_wise` matches stock. | [M14.2](../tasks/M14.2-cpufreq-thermal.md#m142l-slow-ramp-physical-cooling-2026-12-12-big-cap-captured-little-needs-sustained-load) |
| G7 | GPU DVFS | ✅ | ✅ G3D cycle counts verify 260.0/682.5/1053.1 MHz. Automatic scaling now beats stock: 498.59 fps matched run (stock 375.05, +33 %) and a 5.5 min soak at median 395.4 / p90 491.7 fps with idle return to 260 MHz, 0 GPU/SysMMU faults. | [M14.4](../tasks/M14.4-performance-parity.md#sustained-gles-soak-m143i-2026-12-14) |
| G8 | devfreq MIF/INT/DISP/CAM/AUD | ✅ `simple_interactive` | ✅ MIF is a real passive devfreq device driven by the GPU OPPs through `required-opps` (260/683/1053 -> 1014/1539/2093 MHz, 568 transitions in the soak, releases to 1014). Camera and video chip ask for memory speed too (`sab`). INT/DISP/AUD stay at the bootloader level, open. | [M14.3](../tasks/M14.3-gpu-dvfs-devfreq.md#bus-devfreq-g8) |
| G9 | Sensors (rotation, proximity in calls, light) via the sensor hub | ✅ `sensorfwd` active; no A50 automatic-brightness profile | ✅ rotation and automatic brightness passed by the owner on rvj (2026-12-26). ⚠️ Proximity screen-off in calls: sensorfwd rejects the sensor type, the same on stock (user space) | M16.2 |
| G10 | GNSS / location | ✅ HAL + NMEA (fix not tested, UD3) | ⚠️ `gnss_if` ported (rvi): chip, gpsd, HAL and NMEA run, 1-2 satellites at a window, no position yet | M16.3 |
| G11 | Hardware video codec (MFC) | ✅ `media.omx` | ⚠️ works in the kernel since rwd/rwe (2026-12-27): H.264, HEVC, VP8, VP9 decoding bit-exact, H.264/HEVC encoding; Ubuntu's GStreamer plays through it in a test. Apps have no access yet (Ubuntu Touch). Samsung's OMX decoders work since `sac` (2026-12-29) | M17.1 |
| G12 | Camera (rear/front sensors, ISP, flash, actuator) | ✅ in Waydroid (UT app crashes, UD4) | ⚠️ driver ported, runs in the emulator without camera chips (images rwg/rwh/rwi, 2026-12-27); on the phone the driver runs and the main, front and wide chips answer; live view and photos of the main camera work in the UT Camera app (rwx); no photo thumbnail (scaler), no JPEG decoding in hardware, front camera live view and photo work, 100 of 100 starts since `rza`; photos without picture faults, quality tuning later (owner); wide and depth cameras start, no fault known, their pictures not judged yet; flash works (rwp) | M17.2, M17.3 |
| G13 | Waydroid | ✅ shipped by the port | ✅ Android 13 ready 34 s after the start (rwt, 2026-12-27), GPU, network and three cameras seen; sound and photos in it not tried yet | M17.4 |
| G14 | microSD card (`dwmmc2`) | ✅ SDXC card in SDR104, raw read 43-67 MB/s | ⚠️ **2026-12-26: rvu reads 79-81 MB/s at 200 MHz (3 x 1000 MB, 0 errors; 600 ms read timeout, stock dividers); 500 MB written and compared, write speed not measured; rvv: removal, re-insertion and mount by Ubuntu Touch work (ext4). FAT32 works since rvw, exFAT built in but not tested.** Before: ✅ **m15v/m15w**: SDR104 at 1.80 V, 103 MHz, raw read **44-46 MB/s** (within stock's range); UT's udisks2 auto-mounts, 16 MiB write **30 MB/s**, unmount ok. Removal/reinsertion hotplug deferred (owner) | M15.3 |
| G15 | Wired headset: jack detection, playback, mic, buttons | ✅ `h2w` switch + `sec/switch/adc` + "Audio Headset Jack" input + exynos9610 audio HALs (no headset plugged during the audit) | ✅ **2026-12-28, `rzk`, owner's headset:** sound left and right, headset microphone clear (only its input is on in the codec while recording), unplugging and plugging in switch at once. Open: cable buttons (this headset has none) | M15.4 |
| G16 | Flashlight / torch (`sm5713-fled`) | ✅ via the camera flash node `/sys/class/camera/flash/rear_flash` (`fimc-is-flash-gpio@0`); stock exposes **no LED class device** | ✅ torch works as a LED device (M15.5), camera flash works (rwp, M17.3); the switch in the UT menu needs a setting in the UT image (UD9) | M15.1, M15.5 |
| G17 | NFC (`sec-nfc`) | ✅ driver bound on stock (`8-0027`), but **no vendor HAL/firmware** on the A50 image and no Ubuntu Touch consumer | ⏸️ **owner disposition 2026-12-14**: no NFC hardware path/consumer - not ported (closed) | M15.6 |
| G18 | Compressed swap (zram) | ✅ config on, Ubuntu Touch swaps to `/dev/zram0` | ✅ works (rwr, 2026-12-27: 469 MB swapped, no wrong data); size 2.8 GB set on the phone and in our Ubuntu Touch branch (2026-12-28) | M18.2 |
| G19 | File transfer over USB (MTP) | ⚠️ function present, but with Samsung's ioctls, which `mtp-server` does not use (from the code, not tested) | ⚠️ driver runs (rwt, 2026-12-27), computer talks to the phone; copy test needs an unlocked phone | M12.13 |
| G20 | Preemptible kernel, hardware watchdog | ✅ `PREEMPT`, `S3C2410_WATCHDOG` on | ✅ `PREEMPT` on since `rzb` (2026-12-28); watchdog on since `sad` (2026-12-29), 60 s, fed by systemd; a crash restarts the phone (`saf`) | M18.2 |
| G21 | Camera, ISP and codec power domains switched off when idle | ✅ | ✅ all four blocks (camera, ISP, JPEG/scaler, video) off when idle and back on use, image rxj (2026-12-27); screen-off current see G3 | M13.5, M17.2 |
| G22 | Video recording with the camera | ⚠️ Ubuntu Touch camera app froze when recording (`log/2026-12-27-m17.2-camera.md`); in Waydroid not tested | ❌ **tested on `rzp`, 2026-12-28: empty file.** Since `rzr` the MFC driver speaks the library's interface: 1080p and 4K at 30 pictures/s pass in the hands-free test (`tools/m17/vidrec.c`). Camera app on `rzr`: complete 4K file with sound (173 pictures, 8.1 s, about 21/s, probably low light). **Playback, 2026-12-29:** Samsung's decoder library works with our driver, every picture right at 1080p and 4K, 4K 47 to 58/s on `sab`. The owner saw choppy playback: the Media Player decodes on the processor (19/s at 4K), an Ubuntu Touch change. Open: 30/s in good light. Only the parts are proven one by one: camera picture, H.264/HEVC encoder in a test, microphone. | M17.3 |

## C. Not yet proven on 6.18 (could still be a gap)

| # | Item | State | Ticket |
|---|---|---|---|
| P1 | Call uplink with the phones apart | recorded as working by owner decision, not measured | M12.9 |
| P2 | A2DP, call/SMS and app open/close memory review on the final M12 images | deferred by the owner | M12.9 |
| P3 | Wi-Fi throughput/latency/power save vs stock; `swlan0` profile migration | Stock 4.14: 2.4 GHz only (2422 MHz, 6-11 Mbit/s PHY), ping avg **78.6 ms**, TCP 5.6 Mbit/s down / 4.3 up. 6.18: ~9 Mbit/s (better) but avg 124 ms (power save). ✅ Same spot, same setting (2026-12-14): equal on 2.4 GHz. **2026-12-28, `rzk` on 5 GHz, which stock never joins:** median about 68 Mbit/s down, 62 up, delay 17-25 ms | M15.2 |
| P4 | Hall sensor / cover transitions | stock registers `hall` + `certify_hall` input devices | ⏸️ **owner disposition 2026-12-14**: no magnet/flip cover available - transitions cannot be exercised; closed as disposition | M15.5 |
| P5 | Bluetooth HFP (headset calls), VoLTE | stock UT has **no IMS/VoLTE properties** (VoLTE not usable); no headset to exercise HFP | ⏸️ **owner decisions 2026-12-15**: VoLTE closed (no IMS on stock UT); HFP **deferred** with the wired headset - revisit after the kernel port is complete | M15.4 |
| P6 | Vulkan (`vulkan.universal9610`) | Stock and the 6.18 candidate match for Mali-G72, Vulkan 1.1.131, 57 device extensions and all 4,096 offscreen pixels. On-screen presentation is present on both: the cube attaches and commits `android_wlegl` buffers and the compositor answers its `wl_surface.frame` callbacks (13 `done` events on 4.14 and on 6.18) and scans every commit (`win_configs == scanned`). A live visual/screenshot confirmation remains owner-side because 6.18 `/dev/fb0` is a static handover snapshot. | [M14.4](../tasks/M14.4-performance-parity.md) · [close-out](../log/2026-12-14-m14-closeout.md) |
| P7 | S1: 10/10 cold boots | never logged as a series | M18.1 |
| P8 | The published clean image on the phone | ✅ `rzp` (2026-12-28): built from a clean clone with `tools/reproduce_a50.py`, all normal checks pass, 0 faults | M18.1 |
| P10 | Restart and power off from the system | works | restart and power-off ✅ on rvl (restart hung on rvj) | M12.11 |
| P11 | USB host/OTG (phone supplies power) | driver supports both roles; not tested on Ubuntu Touch | ✅ `rzi` (2026-12-28): mouse, keyboard and pendrive tested by the owner, 5.1 V up to 0.9 A, laptop stays host and supply | M12.5 |
| P9 | Audio after a contained storm | dead until reboot (re-arm not exercised) | M13.7 (resume path re-arms) |

## D. Out of parity scope

| Item | Why |
|---|---|
| Fingerprint (ET713) | broken on stock too (UD5); non-goal (`00-goal.md`) |
| MST, FM radio, HDCP, VIPX/NPU, Knox/TZ debug | not used by stock Ubuntu Touch; non-goals |
| G2D | not needed for the measured single-layer path (`reference/m74-g2d/decision.md`); reopen only if a parity test needs it |

## E. How each gap is closed (mainline-first)

Each gap ticket carries a "Mainline route (check first)" section; the per-area mainline status lives in the tracker in
`12-engineering-practices.md` §4. Summary: idle/suspend → mainline `exynos-pmu` model + `cpuidle-psci` (M13.3/M13.4
ADR); DVFS → ACPM DVFS clocks + OPP + `cpufreq-dt`/`exynos-bus` (M14); microSD → `dw_mmc-exynos`; headset → `rt5665`;
flash → LED-class-flash; NFC → check `s3fwrn5`; GNSS → `drivers/gnss`; MFC → check `s5p-mfc`; SCSC, ABOX, modem, CHUB,
display, Mali and camera stay downstream (vendor-blob ABI or no mainline framework) and are marked so.

## F. Accepted limitations and follow-up

This list preserves the conditions under which earlier work was closed or carried forward. Some entries are
validation gaps rather than confirmed regressions. The milestone or ADR named in each row is the source for
its disposition. Use the existing follow-up tickets and bring any still-open stock behavior into M18.2.
[Historical investigations](08-open-questions.md).

| ID | Milestone and accepted or carried limitation | Evidence needed to close |
|---|---|---|
| L01 | **M1–M3 boot packaging.** The tested gzip BOOT failed and the external boot.img ramdisk remains a known issue for 6.18. The current route embeds the ramdisk. [M1.4](../log/2026-11-04-M1.4-compressed-image.md) · [Boot investigation](08-open-questions.md) | M18.1 verifies cold boots and rollback with the published package. Compare with stock's external-ramdisk behavior and investigate if it limits boot, maintenance, recovery or reproducibility. |
| L02 | **M1–M2 crash logs and first light.** The M2 DoD moved from pstore/framebuffer text to DSS and stock recovery readout. First light used stock DT and skipped MCT. [M2 decision](05-plan.md#m2--first-light-on-618) | M3 established the custom DT and readout. M7 established display output. Recheck the final image's crash-log and recovery paths and document the stock-equivalent readout in M18.1. |
| L03 | **M3–M5 storage limits.** Diagnostic init and read-only userdata closed M3. M5 ran Halium's own init and enabled writes within userdata. WRITE SAME stays guarded. Since `rzk` (2026-12-28) UNMAP (discard) passes inside userdata only, as ext4 uses it on stock. [M3 decision](05-plan.md#m3--storage--usb-access) · [M5.2](../tasks/M5.2-userdata-writes.md) | Preserve the write guard. Discard verified on `rzk`: 38.9 GiB trimmed, system images and backups unchanged. Verify sustained userdata use, and recovery on the final image in M18.2. |
| L04 | **M4 SoC bring-up.** Domains were reported read-only. Real I2C froze and left S2MPB03, keys and PL330 unverified in M4. Later work recovered I2C and keys. [M4 decision](05-plan.md#m4--core-soc) · [M8.1](../tasks/M8.1-real-i2c.md) | M13.6–M13.8 verify required domain sequencing and resume. Check stock consumers of S2MPB03 and PL330 in M15.1 and exercise those paths on the final image. |
| L05 | **M4/M7/M12 frequency and thermal control.** CPUs and GPU stay at boot rates, devfreq is pending, and temperature readout alone does not prove throttling. [M4.7](../tasks/M4.7-cpufreq-acpm-dvfs.md) · [G5–G8](#b-gaps--618-is-worse-than-stock-today) | M14 validates the firmware and cooling controls, then compares performance, temperature and power with stock. |
| L06 | **M5 Halium config.** The legacy checker exceptions were accepted for bring-up, with an explicit owner request to revisit. [M5 decision](05-plan.md#m5--ubuntu-touch-userspace-boots-no-hardware-hals-yet) | M18.2 re-runs the checker and records evidence for the 6.18-native equivalents and remaining consumer needs. |
| L07 | **M5–M6 runtime masks.** The four initial HAL masks were removed in M6.4. BlueZ replaced the Android BT route and uses an intentional bluebinder mask. M12 restored repowerd, while autosuspend and `sleep.target` remain masked. [M5/M6 plan](05-plan.md#m5--ubuntu-touch-userspace-boots-no-hardware-hals-yet) · [ADR-0008](decisions/ADR-0008-native-bluez-bluetooth.md) | M13.8 removes the remaining power masks after suspend works. M15.4 and M17.4 verify relevant Bluetooth modes and any remaining Android consumer requirements. |
| L08 | **M6 secure services and task profiles.** ADR-0004 defers TEEGRIS. Six reserved or secure ION heaps are unsupported, and legacy Android profiles produce cgroup v2 setup warnings. [M6 follow-up](08-open-questions.md#m6-runtime-follow-up-2026-11-14) · [ADR-0004](decisions/ADR-0004-defer-teegris-runtime.md) | Check stock consumers in M15.1. Exercise media, camera and Waydroid in M17 and compare Android scheduling and memory behavior in M18.2. Any required secure service or heap needs an implementation ticket and evidence. |
| L09 | **M7 graphics acceptance.** S2 used Lomiri's GLES compositor. The accepted soak was an idle greeter. M8 later added an interactive soak. Complex/multi-layer, video/YUV, transforms, virtual displays and protected content remain unverified where stock supports them. [M7.4](../tasks/M7.4-g2d-if-required.md) · [M7.5](../tasks/M7.5-graphics-integration-soak.md) | M14.3/M14.4 compare GPU performance and Vulkan. M17 and M18.2 exercise stock composition cases. Revisit G2D if a measured path needs it. |
| L10 | **M7 HAL overlays.** M10.4 retired ADR-0005 and restored Android audio. ADR-0006 still defers the GStreamer hybris codec plugin. [ADR-0005](decisions/ADR-0005-defer-android-audio-hal.md) · [ADR-0006](decisions/ADR-0006-defer-gst-hybris-codecs.md) | M17.1 removes the codec placeholder after stable OMX and verifies hardware decode and session startup. |
| L11 | **M8 input follow-up.** M12.6 restored power-key blanking and touch power-down. The startup IRQ burst was measured on both kernels. Physical hall transitions, intermittent USB drops, and controlled app-close memory recovery were carried out of M8. [M8 decision](05-plan.md#m8--input-touch-keys-hall-vibrator) | Hall transitions in M15.5. USB in L15. Compare the post-app idle tail in M12.9 and M18.2. |
| L12 | **M9 Wi-Fi and Bluetooth.** WPA2 and A2DP passed. Wi-Fi power save, latency, throughput and stock `swlan0` profile migration were deferred. Headset calls and VoLTE still need a stock comparison. [M9 decision](05-plan.md#m9--wi-fi--bluetooth-scsc) · [P3/P5](#c-not-yet-proven-on-618-could-still-be-a-gap) | M12.10 checks S4 autoconnect. M15.1/M15.2 compare Wi-Fi modes and performance, and M15.4 checks the Bluetooth/headset paths with stock support. |
| L13 | **M10–M12 call and audio evidence.** M10/M11 deferred C7 and the owner heard A2DP on the final M11 stack. M11 accepted uplink as working before a separated-phone check. M12.9 deferred the separated call, SMS, A2DP and controlled memory steps on the integrated build. [M11.4](../tasks/M11.4-modem-integration.md) · [M12.9](../tasks/M12.9-power-integration.md) | Finish M12.9 and repeat the checks after wake in M13.7 and on the final image in M18.2. |
| L14 | **M12 audio fault and clock carryover.** R13 containment passed. Audio recovery after a contained storm is unverified. ADR-0014 replaced temporary fixed PERI/CMGP clocks and keeps two shared TOP gates on with automatic leaf gating. [ADR-0013](decisions/ADR-0013-abox-dsp-stop-containment.md) · [ADR-0014](decisions/ADR-0014-cmu-peri-cmgp-validated-automatic-mode.md) | M13.7 verifies audio re-arm and clocks after sleep. M13.8 compares screen-off power against stock. |
| L15 | **M12 USB closure.** Laptop RNDIS works without the M5 override. One 14.5-minute run saw zero disconnects. The cause of earlier re-enumeration remains unknown. Wall-charge reporting through the new path, Type-C role switching and host/OTG were outside the closure result. [M12.5](../tasks/M12.5-usb-c-role-and-usb-modes.md) | M13.7 exercises reconnects after sleep. M15.1 checks stock OTG and cable/role modes. M18.2 tests matching stock-supported modes, wall-charger transitions and sustained gadget use. |
| L16 | **M12 charging and display limits.** Charge control ran on the wall charger. The M12.4 closure lacks a matched capacity-rise sample and wall-charger supply transitions. SIOP, top-off and thermal derating remain outside that implementation. Basic panel brightness works. UI mapping, HBM/ELVSS and saved-level restore remain untuned. [M12.4](../tasks/M12.4-battery-charger-fuelgauge.md) · [M12.6](../tasks/M12.6-blank-power-touch-hall.md) | Find or capture the capacity-rise evidence. Compare stock charge behavior across supported states and temperatures, and panel levels across blank/unblank, ambient-light and high-brightness conditions in M15.1/M18.2. |
| L17 | **M13 interim deep idle.** The owner approved an interim profile with C2 and A73 C3 after `m13s17` returned early. Automatic suspend stays masked. [M13 plan](05-plan.md#m13--exynos-power-management-pmucalcmu-cal-cpupm-exynos-pmacpm-suspend--deep-idle) · [G2–G4](#b-gaps--618-is-worse-than-stock-today) | M13.6–M13.8 still verify RTC and other wake sources, deep suspend, device resume and automatic suspend. Compare measured failures and current draw with stock. |
| L18 | **Final publication and coverage.** Several milestone builds verified hashes or component equality without flashing the final published image. The single-image cold-boot series and long parity soak are still open. [P7/P8](#c-not-yet-proven-on-618-could-still-be-a-gap) · [M18.2](../tasks/M18.2-full-parity-soak.md) | Complete M18.1–M18.3 with the published build, recorded evidence and reproducible inputs. |

The feature rows in sections B and C are also open follow-ups, including the previously stretch device features.
Keep existing project scope decisions under section D. Stock evidence of a needed behavior should be recorded and
resolved through the parity plan.
