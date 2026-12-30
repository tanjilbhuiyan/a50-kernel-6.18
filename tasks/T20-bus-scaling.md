# T20 — System, display and audio buses follow the load
Status: todo · Group: C (Battery and speed) · Size: M · Needs: phone · From: M14.3, G8

## Goal
INT, DISP and AUD slow down when idle, today they keep the speed of the bootloader.

## Steps
1. Use the mainline `exynos-bus` driver as for the memory bus.
2. One bus per image: INT, DISP, AUD.

## Done when
- [ ] Each bus changes its speed under load and idle.
- [ ] No picture or sound faults; current not higher.
