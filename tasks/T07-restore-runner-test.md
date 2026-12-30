# T07 — Tests of the restore script run again
Status: todo · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop · From: M10-R2

## Goal
The four laptop tests of the stock-restore script pass.

## Steps
1. `tools/m10/runner_postflight_unittest.py`: add a mock build record, separate checks before and after the flash.

## Done when
- [ ] 4 of 4 pass, plus one case with a rejected image and no flash.
