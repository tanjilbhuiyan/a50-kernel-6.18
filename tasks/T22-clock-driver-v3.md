# T22 — Clock driver at the newest public version
Status: todo · Group: D (Newer and open drivers) · Size: M · Needs: laptop, one flash · From: M4, docs/12

## Goal
Our clock driver follows the version under review for official Linux (v3, July 2026).

## Steps
1. Compare ours with v3 (patchew.org, `20260722-exynos9610-clocks-v3`).
2. Take its fixes; keep our extra blocks (camera, video, sound) as separate patches.

## Done when
- [ ] Difference to v3 is only our own patches, each with a reason.
- [ ] All normal checks pass.
