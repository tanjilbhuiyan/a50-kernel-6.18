# T07 — Tests of the restore script run again
Status: done 2026-12-31 · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop · From: M10-R2

## Goal
The four laptop tests of the stock-restore script pass.

## Steps
1. `tools/m10/runner_postflight_unittest.py`: add a mock build record, separate checks before and after the flash.

## Done when
- [x] 6 of 6 pass: the four old cases, a rejected image and a damaged rollback image, both without a flash.

Found on the way: with a damaged rollback image `tools/m32_run_test.sh` stopped without flashing, but its explanation was never printed. Fixed.
