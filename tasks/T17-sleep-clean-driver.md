# T17 — Sleep driver in the style of mainline
Status: todo · Group: B (Deep sleep) · Size: L · Needs: laptop, phone · From: M13.2, M13.3, ADR-0015

## Goal
The sleep code is part of the normal power drivers, without test code.

## Steps
1. Move what is needed from `exynos9610-sleep.c` into `exynos-pmu` and the standard PSCI path.
2. Binding, driver and device tree as separate patches; `checkpatch --strict`, `dtbs_check`.

## Done when
- [ ] T13 passes again with the clean driver.
- [ ] No test switch or fixed register list without an explanation is left.
