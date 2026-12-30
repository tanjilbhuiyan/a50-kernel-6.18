# T06 — Power driver cleans up after a failed start
Status: todo · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop, one flash · From: M13-R5

## Goal
If `exynos-pmu` fails to start, no callback stays behind.

## Steps
1. `drivers/soc/samsung/exynos-pmu.c`: announce deep idle last, take back every callback on a later error.
2. Test with a forced error.

## Done when
- [ ] Forced error leaves no callback.
- [ ] Normal start: idle states used as before.
