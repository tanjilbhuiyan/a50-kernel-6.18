# T05 — GPS queue uses one checked position
Status: todo · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop, one flash · From: M16-R2

## Goal
The GPS driver checks and uses the same queue position.

## Steps
1. `drivers/misc/gnss_if/exynos9610-gnss.c`: hand the checked head from the space check to the copy.
2. Extend the queue test with a head that changes in between.

## Done when
- [ ] Queue test passes.
- [ ] GPS service starts and satellites are listed as before.
