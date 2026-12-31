# T12 — Phone wakes up with Wi-Fi on
Status: step 1 done (three causes excluded), step 2 next · Group: B (Deep sleep) · Size: L · Needs: phone, owner at the keys · From: M13.6, KI-01

## Goal
Find and remove the one reason why no wake-up arrives after the memory went down for the second time.

## Steps
1. One test each, in this order: without the restart guard; wake-up mask 0x0650 as stock; big-core order 0x2204 to 0x24a8 as stock.
2. If all fail: trace of the power chip compared with stock, before any other change.

## Done when
- [ ] 5 of 5 sleeps of 6 s with only Wi-Fi on wake by the clock alarm.
- [ ] Storage without errors after each.

## Results
- 2026-12-31, step 1: restart guard, wake-up mask 0x0650 and the fast cluster are excluded, also all register differences together (13 of 13 failures). `log/2026-12-30-m13.6-marks.md`, section T12.
- A short press of the power key does not wake the phone either.
- Step 2: the stock kernel prints the events of the power chip itself (debugfs `acpm_framework/log_level`), no new image needed.
- Step 2, first try: no data, the stock kernel crashed with the screen on and the cable in. Next try with `boot-stock-usb.img` (access over USB, not Wi-Fi), screen off, cable out.
- Step 2, second try: stock slept 5.3 s with the memory off 5 times and came back (Wi-Fi on, not connected). The events inside the sleep are still missing; image `boot-stock-apmlog2.img` prints them and is
  ready, not flashed. Details and next commands: `log/2026-12-30-m13.6-marks.md`.
- 2026-12-31, stopped: state, all runs and next steps in `log/2026-12-31-t12-deep-sleep-handoff.md`.
