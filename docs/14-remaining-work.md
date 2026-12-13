# Remaining work — the complete inventory (2026-12-14, after M14 closed)

Snapshot: 97 tickets, **65 done**, 19 todo, 1 in progress, 8 superseded/parked/moved, 2 dropped.
M0–M14 are closed except the leftovers below. **12 of 22 parity rows are still short of "equal or better"**, and they map
onto M15–M18. Sizing: S ≈ one session, M ≈ a few sessions, L ≈ a week+ of sessions, XL ≈ multi-week.

## A. Kernel work that is still open (the port itself)

| # | Item | Size | Why it matters | Blocked by |
|---|---|---|---|---|
| 1 | **G2 system suspend (`mem`) + wake sources** (M13.6) | XL | S9's 10-cycle suspend and the daily-use battery drain both depend on it. ACPM type-2 RTC read still returns `-ETIME`; wake mask `0x650` unproven; PSCI deep entry (`0x400`) not implemented | kernel only |
| 2 | **G4 automatic suspend + G3 screen-off drain** (M13.8, M12.7) | M | `sleep.target`/autosuspend are still masked; needs #1 | #1 |
| 3 | **M13.7 resume/call/SMS wake** | S | resume path for calls/SMS after suspend | #1 + a call/SMS in hand |
| 4 | **M13.5 C3 integration** out of TEST-ONLY `cpd_cl1`, M13.1 bookkeeping | S | already measured (92–94 % A73 residency), just needs to be made permanent | kernel only |
| 5 | **G14 microSD (`dwmmc2`)** (M15.3) | M | 6.18 has **no mmc host at all**; needs a DT node + `dw_mmc-exynos` 9610 data | card to verify |
| 6 | **G16 flashlight (`sm5713-fled`)** (M15.5) | M | stock exposes only `/sys/class/camera/flash/rear_flash` (no LED class); vendor has a 703-line platform driver to adapt to a mainline LED-class-flash/V4L2-flash cell | torch toggle (a script can verify the fuel-gauge current jump) |
| 7 | **G15 headset jack detect** (M15.4) | M | stock uses Samsung-only JD1+JD2 on the RT5665; UT expects routing through PulseAudio | **wired headset — owner has none** |
| 8 | **P4 hall / cover** (M15.5) | S | `hall` + `certify_hall` input devices exist; only the SW_LID transition is unverified | **magnet — owner has none** (any magnet works: fridge/neodymium) |
| 9 | **G17 NFC** (M15.6) | L or disposition | stock has the `sec-nfc` i2c shim bound but **no vendor HAL/firmware**; UT ships `nfcd` expecting an NCI device; 6.18 has no NFC node | owner approval for the disposition |
| 10 | **G1 Wi-Fi autoconnect/WPA3, M12.10 profile hygiene, M15.2 `swlan0` migration** | S | association works; autoconnect/profile migration and one autoconnect boot remain | phone only |
| 11 | **G9 sensors** (M16.2) | XL | `contexthub`/nanohub not ported: rotation, proximity-in-call, light | kernel + stock HAL |
| 12 | **G10 GNSS** (M16.3) | L | `gnss_if` shdmem not ported | kernel + outdoor fix |
| 13 | **G11 hardware video decode (MFC)** (M17.1) | XL | `vendor.media.omx` + MFC; ADR-0006 placeholder removal | kernel + codec firmware |
| 14 | **G12/G13 camera (fimc-is2 + sensors + actuator + flash)** (M17.2, M17.3) | XL | 2×5, 4ha, gc5035, imx576, dw9808, sm5713 flash | kernel + camera HAL |
| 15 | **M17.4 Waydroid** | M | needs #13/#14 for real parity, starts standalone | userspace |
| 16 | **M0.5 microphone captures no voice** (tracked defect) | S | UT-image session artefact, not kernel | UT build |
| 17 | **M4.3 S2MPB03 regulators / PL330 DMA** | S | the two PMIC/DMA bits left from M4 | kernel (low priority) |

## B. What is left of the finished milestones

- **M12.9** (power integration/DoD): non-interactive part passed; S7 call/SMS and S8 A2DP, app-memory cycle outstanding.
- **M12.10**: one autoconnect boot + phone-side Wi-Fi profile hygiene (needs #10 above).
- **M13.1**: stock idle/suspend baseline bookkeeping only.
- **M14** owner-side: interactive UI-smoothness scroll check, one call + SMS, one A2DP tone.

## C. Closing the project (M18)

| # | Item | Size | Notes |
|---|---|---|---|
| 18 | **M18.1** published image + S1 (10/10 cold boots) | M | needs the clean export/publication of the final series |
| 19 | **M18.2** full S3–S11 regression + multi-day daily-use soak (battery drain ≤ stock) | L | depends on #1–#3 (suspend) for the drain part |
| 20 | **M18.3** final publication + handoff (Halium config checker revisit, owner request from M5) | M | doc/tooling |

## D. Effect of the owner's missing accessories

- **No wired headset** → #7 (G15) cannot be **verified**; it can still be *implemented* by reading the stock JD1/JD2 code, but
  the DoD demands evidence on both kernels, so the honest choice is either (a) borrow any 3.5 mm headset with a mic for 10
  minutes, or (b) record an owner-approved disposition "unverifiable, jack detect deferred".
- **No magnet/flip cover** → #8 (P4 hall) cannot be exercised physically; same two options (any magnet works, including a
  fridge magnet or an old headphone driver magnet), otherwise disposition.
- Everything else in this inventory needs no accessory the owner is missing (card: needs a microSD; torch: script-verifiable
  through the fuel gauge; NFC: disposition; the rest is kernel/userspace work).
