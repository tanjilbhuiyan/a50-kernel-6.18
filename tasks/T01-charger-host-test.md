# T01 — Charger tests on the laptop run again
Status: todo · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop · From: M12-R5

## Goal
The seven charger checks run again on the laptop.

## Steps
1. Bring the mock in `tools/review/sm5713_unittest.py` up to the present driver (USB supply, flash boost, locks).
2. Add cases for a failed register write; they must fail on the present driver (they prove T02).

## Done when
- [ ] All seven old checks pass.
- [ ] The new failure cases fail before T02 and pass after it.
