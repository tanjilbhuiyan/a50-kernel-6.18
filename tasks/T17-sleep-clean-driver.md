# T17 — Sleep driver without test code
Status: todo · Group: B (Deep sleep) · Size: M · Needs: laptop, phone · From: M13.2, M13.3, ADR-0015

## Goal
The sleep driver that works in T13 is ready for the release.

## Steps
1. Remove test switches, marks and unused register lists from `exynos9610-sleep.c`.
2. Clean patches on top of the release branch. Moving the code into the mainline power drivers comes later.

## Done when
- [ ] T13 passes again with the clean driver.
- [ ] No test switch is left; every register list has an explanation.
