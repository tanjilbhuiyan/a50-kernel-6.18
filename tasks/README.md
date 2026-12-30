# tasks/ — tickets

One file per task. A ticket is the unit a session works on ("work on
`tasks/M1.1-…`"). Tickets exist only for the current and next milestone;
later milestones get tickets when we reach them (evidence first, Rule 1).
Exception (owner, 2026-12-05): tickets for M13–M18 were written at once for the parity plan
(`docs/11-parity.md`); refine each with evidence when its milestone starts.

## Status values
`todo` · `in-progress` · `blocked (reason)` · `done (log/…)` · `dropped (reason)`

## Rules
- A ticket is done only when **every** acceptance criterion has evidence in `log/`.
- Change scope → edit the ticket (and `docs/05-plan.md` if the milestone changes) first.
- `Needs phone: yes` tickets wait for M0 DoD and require the owner present.

## Focus tickets (owner, 2026-12-31): all remaining work

**Fixed goal: Ubuntu Touch on our 6.18 kernel, every feature equal to or better than the stock kernel, then release.**

The release needs groups A, B, C, E and F: 32 tickets. Group D (8 tickets) is not part of it. The M tickets below stay as history.

Rules:
- A driver that works stays, no matter where it comes from. No driver is replaced before the release.
- A driver that is missing or broken: use an open one if it exists and fits, otherwise Samsung's.
- Converting to open drivers and sending code to official Linux comes after the release, when there is time.
- One ticket, one goal. One ticket at a time. One change per flash. Size: S small, M medium, L large.
- A new finding becomes a new ticket. It joins the release only if something is worse than stock or broken, otherwise it goes to D.

Order: A, B, C, F. Group E whenever the owner has time, before F.

### A. Small fixes, then beta 2

| ID | Ticket | Size | Needs | From | Status |
|---|---|---|---|---|---|
| [T01](T01-charger-host-test.md) | Charger tests on the laptop run again | S | laptop | M12-R5 | done 2026-12-31 |
| [T02](T02-usb-power-state.md) | USB supply state stays true after an error | S | laptop, one flash | M12-R4 (High) | done 2026-12-31 |
| [T03](T03-torch-limit.md) | Flash can not stay on longer than 1.5 s | S | laptop, one flash | M15-R1 | fixed in `sam`, one photo with flash open |
| [T04](T04-mtp-short-read.md) | USB file copy loses no bytes | S | laptop, one flash | M17-R1 | fixed in `san`, real copy is T32 |
| [T05](T05-gnss-queue.md) | GPS queue uses one checked position | S | laptop, one flash | M16-R2 | fixed in `sao`, satellites under open sky open |
| [T06](T06-pmu-probe-error.md) | Power driver cleans up after a failed start | S | laptop, one flash | M13-R5 | done 2026-12-31 |
| [T07](T07-restore-runner-test.md) | Tests of the restore script run again | S | laptop | M10-R2 | done 2026-12-31 |
| [T08](T08-charger-detect-delay.md) | Charger is detected at once | M | laptop, one flash | M12.5 | done, confirmed 2026-12-31 |
| [T10](T10-release-config.md) | Release kernel without test code | M | laptop, one flash | docs/12 part 2 | done 2026-12-31 |
| [T11](T11-beta2.md) | Publish beta 2 | M | laptop, one flash | M18.3 | done 2026-12-31 |
| [T41](T41-wifi-address.md) | Wi-Fi always uses the factory address | S | laptop, one flash | seen 2026-12-31 | todo |

### B. Deep sleep

| ID | Ticket | Size | Needs | From | Status |
|---|---|---|---|---|---|
| [T12](T12-sleep-wake-wifi.md) | Phone wakes up with Wi-Fi on | L | phone, owner at the keys | M13.6, KI-01 | step 1 done, step 2 next |
| [T13](T13-sleep-wake-all.md) | Phone wakes up with everything on | M | phone | M13.6, G2 | todo |
| [T14](T14-sleep-wake-keys.md) | Power key, alarm and charger wake the phone | S | phone, owner | M13.6 | todo |
| [T15](T15-sleep-wake-call.md) | Calls, SMS and Wi-Fi data wake the phone | M | phone, owner, second phone | M13.7 | todo |
| [T16](T16-sleep-devices.md) | Everything works after a sleep | M | phone | M13.7, M10-R1, M12-R3 | todo |
| [T17](T17-sleep-clean-driver.md) | Sleep driver without test code | M | laptop, phone | M13.2, M13.3, ADR-0015 | todo |
| [T18](T18-sleep-automatic.md) | Automatic sleep switched on | M | phone | M13.8, G4 | todo |

### C. Battery and speed

| ID | Ticket | Size | Needs | From | Status |
|---|---|---|---|---|---|
| [T19](T19-screen-off-current.md) | Screen off, awake: 72 mA or less | M | phone | M13.5, M16.2, G3 | todo |
| [T20](T20-bus-scaling.md) | System, display and audio buses follow the load | M | phone | M14.3, G8 | todo |
| [T21](T21-speed-check.md) | Speed compared with stock in daily things | M | phone, owner | M14.4, S11 | todo |

### E. Tests by hand

| ID | Ticket | Size | Needs | From | Status |
|---|---|---|---|---|---|
| [T29](T29-test-gps.md) | GPS finds the position | S | owner, 20 min outdoors | M16.3, G10 | todo |
| [T30](T30-test-headset.md) | Headset before the start, headset buttons | S | owner, headset with buttons | M15.4, G15 | todo |
| [T31](T31-test-video-daylight.md) | Video in daylight | S | owner | M17.3, G22 | todo |
| [T32](T32-test-usb-copy.md) | Copy files over USB | S | owner, laptop | M12.13, G19 | todo |
| [T33](T33-test-hotspot.md) | Hotspot | S | owner, second phone | M9.3 | todo |
| [T34](T34-test-calls.md) | Calls, SMS and Bluetooth headset | S | owner, second phone, Bluetooth headset | M12.9, P1, P2, P5 | todo |
| [T35](T35-test-waydroid.md) | Waydroid sound and cameras | S | owner | M17.4, G12, G13 | todo |
| [T36](T36-test-exfat.md) | exFAT memory card | S | owner, card that may be erased | M15.3, M12.12, G14 | todo |

### F. Finish

| ID | Ticket | Size | Needs | From | Status |
|---|---|---|---|---|---|
| [T37](T37-stock-restore.md) | Way back to stock is proven | S | owner | M12.11, M12.12, M15.3 | todo |
| [T38](T38-cold-starts.md) | Ten cold starts | S | owner, about 15 min | M18.1, S1, P7 | todo |
| [T39](T39-daily-use.md) | Several days of daily use | M | owner | M18.2, S10 | todo |
| [T40](T40-final-release.md) | Final release | S | laptop | M18.3, S11 | todo |

### D. Later, after the release (no fixed date)

| ID | Ticket | Size | Needs | From | Status |
|---|---|---|---|---|---|
| [T09](T09-iommu-warnings.md) | No IOMMU warnings at the start | S | laptop, one flash | A4 in docs/14 | later |
| [T22](T22-clock-driver-v3.md) | Clock driver at the newest public version | M | laptop, one flash | M4, docs/12 | later |
| [T23](T23-speaker-amp.md) | Speaker amplifier with the mainline driver | M | phone, owner listens | M10.3 | later |
| [T24](T24-pmic-driver.md) | Power chip with the mainline driver family | M | laptop, one flash | M4.3 | later |
| [T25](T25-sensor-cleanup.md) | Sensor code without unused parts | S | laptop, one flash | M16.2 | later |
| [T26](T26-idle-one-path.md) | One code path for processor idle | S | laptop, one flash | M12.7, M13.5 | later |
| [T27](T27-send-upstream.md) | Offer finished fixes to official Linux | M | laptop, owner decides | docs/12 part 4 | later |
| [T28](T28-open-graphics-study.md) | Study: open graphics driver | M | laptop | ADR-0002, R2 | later |

## Index of the M tickets (history)

| ID | Title | Needs phone | Depends on | Status |
|---|---|---|---|---|
| M0.1 | Root SSH key on the phone | yes | — | done (log/2026-11-02-M0.1-root-ssh.md) |
| M0.2 | Baseline function checklist | yes | M0.1 | done (log/2026-11-02-M0-baseline-checklist.md) |
| M0.3 | USB access despite PD detection | yes | M0.1 | done (log/2026-11-02-M0.3-usb-access.md) |
| M0.4 | Diagnose baseline audio failure (kernel vs userspace) | yes | M0.2 | done (log/2026-11-02-M0.4-audio-diagnosis.md): userspace config |
| M0.5 | Microphone captures no voice (tracked defect) | yes | M0.4 | deferred: UT-image session |
| M1.1 | Reproduce baseline 4.14 kernel byte-identically | no | — | done (log/2026-11-01-M1.1-reproduce-baseline.md) |
| M1.2 | Build ACK android17-6.18 GKI for arm64 | no | — | done (log/2026-11-01-M1.2-ack-build.md) |
| M1.3 | Capture the vendor kernel ABI (contract capture) | yes | M0, M0.4 | done (log/2026-11-02-M1.3-contract-capture.md) |
| M1.4 | Does S-Boot boot a compressed Image? | yes | M0, M1.1 | done (log/2026-11-04-M1.4-compressed-image.md): gzip FAIL, lz4 untested |
| M1.5 | Working ramoops/pstore crash log | yes | M0, M1.1 | done (log/2026-11-04-M1.5-ramoops.md): last_kmsg works, ramoops@0xf9d10000 empty |
| M2.1 | A50 device tree for 6.18 (first-light subset) | no | M1.2 | done (log/2026-11-01-M2.1-dt.md; fb format risk accepted) |
| M2.2 | Minimal 6.18 defconfig + boot.img within budget | no | M1.2, M1.4 | done (log/2026-11-04-M2.2-firstlight-build.md) |
| M2.3 | DTB/DTBO partition images in stock dt_table format | no | M2.1 | done (log/2026-11-02-M2.3-dt-images.md) |
| M2.4 | First light on the phone | yes | M2.1–M2.3, M1.5 | done (log/2026-11-04-M2.4-diag-build.md, Test 19; DoD amended) |
| M3.1 | Boot 6.18 with our own DTB/DTBO | yes | M2.3, M2.4 | done (log/2026-11-07-M3.1-our-dt.md) |
| M3.2 | Readout at any time (panic hook + delayed dump) | yes | M3.1 | done (log/2026-11-07-M3.2-readout.md) |
| M3.3 | Exynos 9610 clock driver (CMUs for UFS and USB) | build no / test yes | M3.1, M3.2 | done (log/2026-11-07-M3.3-clocks.md) |
| M3.4 | Exynos 9610 pinctrl data (backport) | build no / test yes | M3.1 | done (log/2026-11-07-M3.4-pinctrl.md) |
| M3.5 | UFS storage, read-only | yes | M3.3, M3.4 | done (log/2026-11-07-M3.5-ufs.md; acceptance reworded) |
| M3.6 | USB device mode (DRD + PHY + gadget) | yes | M3.3, M3.4 | done |
| M3.7 | Halium initramfs on 6.18: mount /data, telnet over USB (M3 DoD) | yes | M3.5, M3.6 | done (caveat in ticket) |
| M4.1 | All 8 CPUs online | yes | M3 | done (log/2026-11-10-M4.1-smp.md) |
| M4.2 | ACPM firmware IPC for Exynos 9610 | yes | M3 | done (log/2026-11-10-M4.2-acpm.md) |
| M4.3 | S2MPU09 and S2MPB03 PMICs, regulators | yes | M4.2, M4.4 | S2MPU09 done; S2MPB03 waits for I2C |
| M4.4 | I2C, PWM, keys, PL330 DMA | yes | M3 | I2C done in M8.1; keys → M8.3; PL330 open (no consumer yet) |
| M4.5 | Power domains | yes | M3 | done (read-only; log/2026-11-10-M4.5-power-domains.md) |
| M4.6 | Thermal (TMU) | yes | M3 | done (log/2026-11-10-M4.6-thermal.md) |
| M4.7 | CPU frequency via ACPM DVFS | yes | M4.1, M4.2, M4.6 | dropped from M4 (owner decision 2026-11-10) |
| M4.8 | Core SoC integration and DoD | yes | M4.1-M4.7 | done (log/2026-11-10-M4.8-integration.md) |
| M5.1 | Halium kernel config, checker clean | build no / test yes | M4 | done (log/2026-11-10-M5.1-halium-config.md; goal reworded, revisit later) |
| M5.2 | Allow writes to the userdata partition only | yes | M5.1 | done (log/2026-11-10-M5.2-userdata-writes.md) |
| M5.3 | Halium's own init boots ubuntu.img to systemd | yes | M5.1, M5.2 | done (log/2026-11-10-M5.3-split-control-test5.md; approved runtime HAL masks) |
| M5.4 | SSH over USB RNDIS; M5 DoD | yes | M5.3 | done (log/2026-11-10-M5.4-usb-ssh.md; temporary usb-moded -f -r, NETDEVICES prerequisite) |
| M6.1 | Android runtime and kernel ABI audit | no (saved evidence first) | M5 | done |
| M6.2 | Binder, ACK ashmem, sync/wakelock interfaces | build no / test yes | M6.1 | done |
| M6.3 | ION ABI, Exynos heaps and SysMMU preparation | build no / test yes | M6.1 | done (measured heap 0; DPU provider probe; limits in ticket) |
| M6.4 | Android container and allocator; M6 DoD | yes | M6.2, M6.3 | done (runtime TEEGRIS deferral; limits in ticket) |
| M7.1 | Display/GPU ABI audit and implementation design | saved evidence first | M6.4 | done (log/2026-11-14-M7.1-display-gpu-audit.md) |
| M7.2 | DPU20 display pipeline and panel | build no / test yes | M7.1 | done (log/2026-11-16-M7.2-d4a-blank-and-close.md) |
| M7.3 | Mali kbase r26p0 port | build no / test yes | M7.1 | done (G2h stock-controlled native/compat memory checks; limits in ticket) |
| M7.4 | G2D if required | if required | M7.1 | dropped (measured single-layer path; decision/reopen conditions in ticket) |
| M7.5 | Accelerated Lomiri integration and soak; M7 DoD | yes | M7.2, M7.3, M7.4 decision | done (log/2026-11-18-M7.5-i3-handler-startup.md; S1 soak, ADR-0005/0006) |
| M8.1 | Real I2C without freezing 6.18 (unblocks M4.4) | yes | M4.4 | done (log/2026-11-18-M8.1-i2c.md; ADR-0007) |
| M8.2 | Melfas MMS touchscreen | yes | M8.1 | done (log/2026-11-18-M8.2-touch.md; blank-state power → M12) |
| M8.3 | Volume and power keys | yes | M8.1 | done (log/2026-11-18-M8.3-keys.md; USB re-enumeration → M12) |
| M8.4 | Hall sensor and vibrator | yes | M8.1 | done (log/2026-11-19-M8.4-hall-vibrator.md; hall events → M8.5) |
| M8.5 | Lomiri input integration, S3 checklist and M8 DoD | yes | M8.2, M8.3, M8.4 | done (log/2026-11-19-M8.5-input-integration.md; M8 DoD met; hall events, memory review → M12) |
| M9.1 | SCSC source, firmware and consumer contract | yes | M8.5 disposition | done (log/2026-11-19-M9.1-scsc-contract.md) |
| M9.2 | SCSC core and transport bring-up | build no / test yes | M9.1 | done (log/2026-11-19-M9.2-scsc-core.md; device-node criterion → M9.3/M9.4) |
| M9.3 | Wi-Fi association and SSH (S4) | yes | M9.2 | done (log/2026-11-19-M9.3-wifi.md; S4 reached, swlan0 profile handling open) |
| M9.4 | Bluetooth, bluebinder and M9 integration (S8) | yes | M9.2, M9.3 | done (log/2026-11-20-M9.4-bluetooth.md; S8 via native BlueZ, ADR-0008/0009) |
| M10.1 | Audio source, firmware and consumer contract | yes (read-only) | M9 | done (log/2026-11-20-M10.1-audio-contract.md) |
| M10.2 | ABOX audio DSP core on 6.18 | build no / test yes | M10.1 | done (log/2026-11-20-M10.2-abox-core.md; A2b card = stock, A2c Wi-Fi with ABOX; publication refresh → M10.4) |
| M10.3 | RT5665 codec, TFA9872 amplifier and the A50 machine driver | yes | M10.2 | done (log/2026-11-22-M10.3-tfa9872.md; earpiece B2h2, speaker B2b5 audible, headset/mic vs stock B2m, ADR-0010) |
| M10.4 | Audio integration and M10 DoD (S6) | yes | M10.3 | done (log/2026-11-26-M10.4-audio-integration.md; M10 DoD met, ADR-0005 retired, reproduce/m10-audio; A2DP re-check C7 passed 2026-12-01) |
| M11.1 | Modem source, firmware and consumer contract (incl. EFS decision) | yes (read-only) | M10 | done (log/2026-11-29-M11.1-modem-contract.md; ADR-0011) |
| M11.2 | Shannon CP IPC core (mcu_ipc, shm_ipc, modem_v1) on 6.18 | build no / test yes | M11.1 | done (log/2026-11-29-M11.2-modem-ipc.md; CP online, M5) |
| M11.3 | RIL and ofono: LTE registration, one call, one SMS (S7) | yes | M11.2 | done (log/2026-11-30-M11.3-ril-ofono.md; call voice via ABOX VSS) |
| M11.4 | Modem integration and M11 DoD (S7) | yes | M11.3 | done (log/2026-11-30-M11.4-modem-integration.md; R13 mitigation merged; post-M11 A2DP C7 passed 2026-12-01) |
| M12.1 | R13 storm containment and a safe fault-injection test | yes (one muted boot) | M11.4 | done (log/2026-12-01-m12.1-containment-boot.md; ADR-0013 A+D+E accepted; clean export + 119-patch publication) |
| M12.2 | Power source, firmware and consumer contract (incl. stock baseline) | yes (read-only) | M11 | done (reference/m12-power/contract.md; UD7 laptop signature, 4.1 % suspend baseline) |
| M12.3 | CMU_PERI and CMU_CMGP as real clocks (replace ADR-0007/0010) | build no / test yes | M12.2 | done (log/2026-12-01-m12.3-cmu-peri.md; B7, C2, D1, ADR-0014) |
| M12.4 | Battery, charger and fuel gauge (SM5713, S9 battery part) | build no / test yes | M12.2 | done (log/2026-12-03-m12.4-charger-control.md; charge progress 78→87 % on 6.18 control, 2026-12-05) |
| M12.5 | USB-C role/VBUS detection and USB modes (S5) | yes | M12.2, M12.4 | **open points → T08.** reopened 2026-12-26: dual-role CC port, sink-only driver passed on rvm; charge detection up to 30 s late is open (log/2026-12-26-usb-udc-missing.md); before: done (log/2026-12-03-m12.5-usb-modes.md; laptop plug/unplug, S5 without the override, UD7, re-enumeration 0/14.5 min dispositioned) |
| M12.6 | Screen blanking power: repowerd, touch power-down, hall transitions | yes | M12.2 (M12.3) | done with limits (log/2026-12-03-m12.6-blanking.md; brightness fixed; hall → M15.5) |
| M12.7 | System suspend/resume and automatic suspend (S9 suspend part) | yes | M12.1, M12.3, M12.4, M12.6 | parked → M13 (log/2026-12-03-m12.7-suspend-scoping.md) |
| M12.8 | CPU DVFS (ACPM) and devfreq | build no / test yes | M12.2 (M12.7) | moved → M14.1–M14.3 (2026-12-05) |
| M12.9 | Power integration, memory review and M12 DoD (S5, S9) | yes | M12.1–M12.8 | **open points → T34, T39.** in-progress (m129r non-interactive part done; S7/S8/memory with the owner open) |
| M12.10 | Wi-Fi regression: `wlan0` stays down on the M12 images (S4) | yes | M12.9 R | done 2026-12-29 (WPA2 and WPA3 reconnect by themselves) |
| M12.11 | Restart and power-off through the PMU | yes (owner) | M12.9 | **open points → T37, T38.** in progress (restart and power-off work on rvl; stock restore check open; log/2026-12-26-m12.11-restart-poweroff.md) |
| M12.12 | 14 s lost at every start (MMC PLL wait, first-light heartbeat) | yes (owner) | M12.3, M15.3 | **open points → T36, T37.** in progress (rvp; log/2026-12-26-m12.12-mmc-pll.md) |
| M12.13 | File transfer over USB (MTP) | yes (owner) | M12.5 | **open points → T04, T32.** driver works (rwt); file copy with an unlocked phone open |
| M13.1 | Power-management contract and stock idle/suspend baseline | yes (read-only) | M12 | **open points → T12.** stock measurements recorded, ticket checks open |
| M13.2 | Suspend-to-idle (s2idle) cycles, RTC wake and PMU binding | yes | M13.1 | **open points → T17.** s2idle dropped after lockup, PMU binding verified, RTC carried forward |
| M13.3 | CPU power sequences in mainline `exynos-pmu` (gs101 model, inert) | build no / test yes | M13.1, M13.2 | **open points → T17.** inert boot passed, patch and DT validation open |
| M13.4 | ADR: idle/suspend route (mainline model vs downstream cpupm/PMUCAL) | no | M13.1, M13.3 | done (ADR-0015 accepted) |
| M13.5 | Deep idle: C2 and C3 | yes | M13.3, M13.4 | **open points → T19.** interim integration in validation; screen-off drain parity open |
| M13.6 | Deep system suspend (`mem`) and wake sources (S9) | yes | M13.5 | **open points → T12 to T14.** **in progress again since 2026-12-29, KI-01 (docs/13-known-issues.md): wakes with Wi-Fi and modem off, not with one of them on (log/2026-12-30-m13.6-marks.md)** (2026-12-27: sleep is entered since rxu, rxv and rxx do not wake; log/2026-12-27-m13.6-sleep-restart.md); G2 stays open. Clock (RTC) works on rvx (2026-12-26, log/2026-12-26-m13.6-rtc.md), alarm open |
| M13.7 | Device resume and call/SMS wake | yes | M13.6 | **open points → T15, T16.** blocked by KI-01 |
| M13.8 | Automatic suspend, screen-off drain and M13 DoD | yes | M13.2–M13.7 | **open points → T18.** blocked by KI-01 |
| M14.1 | ACPM DVFS: firmware tables and boot rates (read-only) | yes (read-only) | M13.3 | done (2026-12-08) |
| M14.2 | CPU frequency scaling and thermal throttling | yes | M14.1 | done on the M14.2 images (physical A73 cap, LITTLE emulation, energy model; later CPU regression tracked in M14.4) |
| M14.3 | GPU DVFS and devfreq (MIF/INT/DISP/CAM/AUD) | yes | M14.1 | done 2026-12-14 (G3D on the ACPM clock at 260/683/1053 MHz, MIF passive through `required-opps`; INT/DISP/CAM/AUD votes deferred) |
| M14.4 | Performance parity, Vulkan and M14 DoD | yes | M14.2, M14.3 | done 2026-12-14 with limits (CPU/GPU beat stock, 906 s dump clean; owner UI check + S7/S8 sample outstanding) |
| M15.1 | Stock parity audit (read-only on stock) | yes (read-only) | — (any time) | done (stock side; owner call/SMS + A2DP + UI checks pending) |
| M15.2 | Wi-Fi performance, power save and profile migration | yes | M12.10, M15.1 | done (power save is the latency variable; 6.18 better than stock with PS off; ship PS on; wlan0 names match) |
| M15.3 | microSD card (`dwmmc2`) | yes | M15.1 | **open points → T36, T37.** **reopened 2026-12-26**: long reads and speed fixed in rvu (about 80 MB/s), write test, card detect and mount passed (rvw); open: exFAT card, stock restore check (log/2026-12-26-m12.12-mmc-pll.md); before: done with limits (SDR104 1.8 V, 44-46 MB/s reads = stock parity, UT mount + 30 MB/s write ok; hotplug deferred) |
| M15.4 | Wired headset (jack detect, audio, buttons) and Bluetooth HFP | yes | M15.1 | **open points → T30, T34.** headset works (owner, 2026-12-28); buttons, plugged before the start and Bluetooth calls open |
| M15.5 | Flashlight (`sm5713-fled`) and hall transitions | yes | M15.1, M12.4 | done (torch cell works; hall disposition - no magnet) |
| M15.6 | NFC (`sec-nfc`) | yes | M15.1 | disposition (no NFC hardware path/consumer) |
| M16.1 | Sensor hub and GNSS contract | yes (read-only) | M15 | done (contract + stock audit recorded; outdoor GNSS fix baseline pending) |
| M16.2 | Sensor hub (CHUB/nanohub) | yes | M16.1 | **open points → T19, T25.** in progress (rotation and automatic brightness passed by the owner 2026-12-26; proximity in calls and screen-off power open; log/2026-12-15-m16.2-sensor-hub-port.md) |
| M16.3 | GNSS (`gnss_if`) | yes (outdoor) | M16.1 | **open points → T05, T29.** in progress (satellites received on rvi, position fix and stock comparison pending; log/2026-12-26-m16.3-gnss.md) |
| M17.1 | Hardware video codec (MFC) | yes | M16 | done 2026-12-29 (Samsung's libraries work too, `sac`); H.263 untested; apps → docs/10 |
| M17.2 | Camera core (fimc-is2) and the rear main sensor | yes | M17.1 | library check passed on the phone (rwf, 2026-12-27), live view works on the phone (rwu, rwv), freeze when the camera closes fixed (rww), JPEG encoder driver works (rwx), photos from the Camera app are saved; thumbnails need the scaler driver |
| M17.3 | Remaining cameras, actuator, EEPROM and camera flash | yes | M17.2, M15.5 | **open points → T31.** cameras, flash and video recording work; 30/s in good light open |
| M17.4 | Waydroid on 6.18 | yes | M17.1 | **open points → T35.** starts on 6.18 (rwt); sound and photo open |
| M18.1 | Published clean image on the phone and S1 cold boots | yes | M17 | **open points → T38.** todo |
| M18.2 | Full parity regression and daily-use soak (S10, S11) | yes | M18.1 | **open points → T39.** todo |
| M18.3 | Final publication and handoff | no | M18.2 | **open points → T11, T40.** todo |
