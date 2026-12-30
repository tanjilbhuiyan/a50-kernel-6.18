# T01 — Charger tests on the laptop run again
Status: done, 2026-12-31 (the second half of the last point is checked in T02) · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop · From: M12-R5

## Goal
The seven charger checks run again on the laptop.

## Steps
1. Bring the mock in `tools/review/sm5713_unittest.py` up to the present driver (USB supply, flash boost, locks).
2. Add cases for a failed register write; they must fail on the present driver (they prove T02).

## Done when
- [x] All seven old checks pass (kernel fe70e8405).
- [x] The new failure cases fail before T02: `usb_off_fail`, `overload_off_fail`; the other five USB cases pass.
- [ ] They pass after T02.

## Result
`python3 -I tools/review/sm5713_unittest.py KERNEL_TREE`: 12 of 14 pass. The two failures are the bug of T02: after a refused "off" the driver reports the USB supply as off
while the chip still supplies. Four faults planted in a copy of the driver (temperature window, limits, foreign supply, charging while supplying) were each found by the matching case.
