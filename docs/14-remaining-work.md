# Remaining work and comparison with stock

**Since 2026-12-31 the work list is [tasks/README.md](../tasks/README.md), T01 to T40 (32 for the release, 8 for later).** This page keeps the comparison with stock (part E).

State: 2026-12-29, image `sac` (Linux 6.18.70, 332 patches). Replaces the inventory of 2026-12-14 (in the git history).
Evidence for each line: [parity register](11-parity.md). Deep sleep is parked as [KI-01](13-known-issues.md) and left out of A to C.

## A. Kernel work

| # | What | Stock 4.14 | 6.18 now | Size |
|---|---|---|---|---|
| A1 | Hardware watchdog (restarts a hung phone, G20) | on | **done** (`saf`, 2026-12-29) | |
| A2 | Current with the screen off (G3) | about 72 mA | median 85 mA (`rzb`) | medium |
| A3 | Speed of the system, display and audio buses (G8) | follows the load | stays at the level of the bootloader; memory speed follows GPU, camera and video | medium |
| A4 | Four warnings of the IOMMU core at every start (`iommu.c:612`) | - | harmless so far, must go before anything is sent to mainline | small |

## B. Works or should work, needs a test by hand

| # | Test | Needs |
|---|---|---|
| B1 | GPS position (G10): 1 to 2 satellites at a window, no position yet; stock was never tested either | 15 to 20 min outdoors |
| B2 | Headset plugged in before the start: is it detected (G15) | headset |
| B3 | Headset buttons | headset with buttons |
| B4 | Video recording at 30 pictures/s in good light (G22) | daylight |
| B5 | File copy over USB (MTP, G19) | unlocked phone, laptop |
| B6 | Another phone joins the hotspot | second phone |
| B7 | Call, SMS, screen off at the ear on the final image (the last one fails on stock too, user space) | SIM, second phone |
| B8 | Bluetooth headset in a call (P5) | Bluetooth headset |
| B9 | Waydroid: sound, photo, wide and depth camera (G12, G13) | owner |
| B10 | exFAT memory card (G14) | a card that may be formatted |

## C. Finish (M18)

1. 10 cold starts with the power button, about 15 min (`tools/m18/cold_boots.sh`).
2. Daily use for several days with measurements (`tools/m18/soak.sh`).
3. Halium configuration checker once more; differences explained.
4. Stock restore with full verification, then the final publication.

## D. Blocked by deep sleep

Automatic sleep (G4), wake by call or SMS (M13.7), and the review findings M10-R1 and M12-R3.

## E. Stock 4.14 against 6.18

| Area | Stock 4.14 | 6.18 | Verdict |
|---|---|---|---|
| Kernel | 4.14.194, no more updates | 6.18.70 LTS | better |
| Processor, short test | reference | 4 to 7 % faster | better |
| GPU | 375 pictures/s | 499 pictures/s | better |
| Wi-Fi | 2.4 GHz only, about 6 Mbit/s | also 5 GHz, about 68 Mbit/s; WPA3 | better |
| Memory card, reading | 43-67 MB/s | 79-81 MB/s | better |
| Microphone | noise only | works | better |
| USB with a laptop | taken for a charger | works | better |
| USB mouse, keyboard, drive | not tested | works | better |
| Camera app | crashed, froze when recording | photo and video work | better |
| Screen, touch, keys, vibrator, brightness | works | works | equal |
| Bluetooth music, speaker, earpiece, headset | works | works | equal |
| LTE, calls, SMS | works | works | equal |
| Rotation | works | works | equal |
| Automatic brightness | no profile | works, with a file in Ubuntu Touch | better |
| Charging, heat limits, compressed swap | works | works | equal |
| Video chip | through Samsung's library | the same, and through the Linux interface | better |
| Waydroid | works | starts, network and cameras seen | not fully tested |
| GPS | position never tested | no position yet | open |
| Current with the screen off, awake | about 72 mA | about 85 mA | worse |
| Hardware watchdog | on | on | equal |
| Deep sleep | works (4.1 % of the attempts failed) | does not wake, so it is off | **worse** |

Comparison figures come from the project's own measurements, see the register for method and limits.

## F. Not part of this kernel project

Changes in Ubuntu Touch, collected in [10-after-kernel-plan.md](10-after-kernel-plan.md): video chip for apps (the Media Player decodes on the
processor today), torch switch, recording frame rate, screen off at the ear.

NFC, fingerprint, hall sensor and VoLTE are closed by the owner or do not work on stock, see the register.
