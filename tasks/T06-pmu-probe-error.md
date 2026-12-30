# T06 — Power driver cleans up after a failed start
Status: done 2026-12-31 · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop, one flash · From: M13-R5

## Goal
If `exynos-pmu` fails to start, no callback stays behind.

## Steps
1. `drivers/soc/samsung/exynos-pmu.c`: announce deep idle last, take back every callback on a later error.
2. Test with a forced error.

## Done when
- [x] Forced error leaves no callback.
- [x] Normal start: idle states used as before.

## Result, 2026-12-31
Kernel e10b1530b, test `tools/review/pmu_probe_unittest.py`: a forced error left 4 callbacks before, 0 now. Deep idle is announced last.
Image `sap` (BOOT 14b91b785fe4bd8e): 0 faults; idle states, USB-C roles, supply, charging, torch, GPS service, MTP, sound and storage as before (`parts.sh`). All eight cores use idle state 1.
