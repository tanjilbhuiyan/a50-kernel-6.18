# T24 — Power chip with the mainline driver family
Status: todo · Group: D (Newer and open drivers) · Size: M · Needs: laptop, one flash · From: M4.3

## Goal
S2MPU09 runs through `sec-acpm` and `s2mps11` in place of our own `s2mpu09-acpm.c`.

## Steps
1. Compare with S2MPG10, which mainline already drives the same way.
2. Add the S2MPU09 tables; keep the rule that only the two microSD supplies may be written.

## Done when
- [ ] Same voltages as before, read back.
- [ ] microSD, clock and power key work.
