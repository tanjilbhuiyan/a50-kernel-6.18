# T03 — Flash can not stay on longer than 1.5 s
Status: fixed in `sam`, one photo with flash open · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop, one flash · From: M15-R1

## Goal
Repeated flash requests can not extend one long flash.

## Steps
1. `drivers/leds/flash/leds-sm5713-torch.c`: start the limit once per flash, need an "off" before the next one.
2. Check in the chip description whether the hardware has its own limit.

## Done when
- [x] Laptop test with overlapping requests stops at 1.5 s.
- [ ] Torch works (checked). Camera flash: not checked yet, take one photo with flash in the group E tests.

## Result, 2026-12-31
Kernel fffaf770b, test `tools/review/flash_limit_unittest.py` (fails on the old code). The limit counts from the first request, and a new flash needs an "off" before.
The stock driver sets no time limit in the chip, so there is none to rely on. Image `sam` (BOOT ab4d618a813fe7b9): 0 faults; idle states, USB-C roles, supply, charging, torch, GPS service, MTP, sound and storage as before (`parts.sh`).
