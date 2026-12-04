# 11 — Feature parity register: stock 4.14 vs 6.18

Owner decision (2026-12-05): **the 6.18 kernel must be equal to or better than the stock 4.14 kernel for every feature
that works on stock.** This register is the checklist for that rule and for S10/S11 (`00-goal.md`). Every row that is
not "equal" or "better" has a milestone ticket. A row closes only with evidence on both kernels (Rule 1); "stock
unverified" rows are measured first in M15.1.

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
| Battery %, charging, charge control (S9 part) | ✅ | ✅ (78 % → 87 % on 6.18 control) | M12.4 |
| Thermal zones | ✅ | ✅ readable (throttling: see B) | M4.6 |
| Audio-DSP fault storm | ⚠️ (4.14 behaviour not characterised) | contained (ADR-0013) | M12.1 |
| Userspace blockers caused by 4.14 (`openat2`, `orphan_file`) | ❌ | **better** | `09-ut-blockers.md` UB2/UP3 |

## B. Gaps — 6.18 is worse than stock today

| # | Feature | Stock 4.14 | 6.18 now | Ticket |
|---|---|---|---|---|
| G1 | Wi-Fi in the latest 6.18 boot | ✅ | ❌ `wlan0` down in m129r (WLBT up) | **M12.10** |
| G2 | System suspend (S9: 10 cycles) | ✅ 4.1 % fail (M12.2) | ❌ only s2idle offered, untested | M13.2, M13.6, M13.7 |
| G3 | Deep idle C2/C3, screen-off drain | ✅ | ❌ WFI only; drain above stock | M13.3–M13.5, M13.8 |
| G4 | Automatic suspend (`sleep.target`, autosuspend unmasked) | ✅ | ❌ masked | M13.8 |
| G5 | CPU frequency scaling | ✅ `energy_adaptive`, LITTLE 1.742 GHz / big 2.314 GHz | ❌ fixed bootloader rate | M14.1, M14.2 |
| G6 | Thermal throttling through DVFS | ✅ | ❌ no DVFS cooling | M14.2 |
| G7 | GPU DVFS | ✅ | ❌ fixed 260 MHz | M14.3 |
| G8 | devfreq MIF/INT/DISP/CAM/AUD | ✅ `simple_interactive` | ❌ boot rates | M14.3 |
| G9 | Sensors (rotation, proximity in calls, light) via the sensor hub | ✅ `sensorfwd` active | ❌ `contexthub` not ported | M16.1, M16.2 |
| G10 | GNSS / location | ✅ HAL + NMEA (fix not tested, UD3) | ❌ `gnss_if` not ported | M16.1, M16.3 |
| G11 | Hardware video codec (MFC) | ✅ `media.omx` | ❌ ADR-0006 placeholder | M17.1 |
| G12 | Camera (rear/front sensors, ISP, flash, actuator) | ✅ in Waydroid (UT app crashes, UD4) | ❌ fimc-is not ported | M17.2, M17.3 |
| G13 | Waydroid | ✅ shipped by the port | ? untested | M17.4 |
| G14 | microSD card (`dwmmc2`) | ? (driver present) | ❌ not ported | M15.1, M15.3 |
| G15 | Wired headset: jack detection, playback, mic, buttons | ? untested (UD8) | ❌ jack detection not ported | M15.1, M15.4 |
| G16 | Flashlight / torch (`sm5713-fled`) | ? | ❌ not ported | M15.1, M15.5 |
| G17 | NFC (`sec-nfc`) | ? driver present, no UT consumer | ❌ not ported | M15.1, M15.6 |

## C. Not yet proven on 6.18 (could still be a gap)

| # | Item | State | Ticket |
|---|---|---|---|
| P1 | Call uplink with the phones apart | recorded as working by owner decision, not measured | M12.9 |
| P2 | A2DP, call/SMS and app open/close memory review on the final M12 images | deferred by the owner | M12.9 |
| P3 | Wi-Fi throughput/latency/power save vs stock; `swlan0` profile migration | 6.18: avg 124 ms, ~9 Mbit/s, stock not measured | M15.2 |
| P4 | Hall sensor / cover transitions | probes, never exercised (no magnet) | M15.5 |
| P5 | Bluetooth HFP (headset calls), VoLTE | untested on both kernels (UD8) | M15.1, M15.4 |
| P6 | Vulkan (`vulkan.universal9610`) | unverified on both (M7 owner request) | M14.4 |
| P7 | S1: 10/10 cold boots | never logged as a series | M18.1 |
| P8 | The published clean image on the phone | never flashed (only hash-equal parts) | M18.1 |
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
