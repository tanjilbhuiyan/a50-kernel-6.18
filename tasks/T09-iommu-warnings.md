# T09 — No IOMMU warnings at the start
Status: todo · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop, one flash · From: A4 in docs/14

## Goal
The four "late IOMMU probe" warnings are gone by fixing the order, not by hiding them.

## Steps
1. Find the four devices.
2. Attach their IOMMU before the driver starts, as other Exynos chips do in mainline.

## Done when
- [ ] 0 warnings at the start.
- [ ] Display, camera and video chip have no memory faults.
