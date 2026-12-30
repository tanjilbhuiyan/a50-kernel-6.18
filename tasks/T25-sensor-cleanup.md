# T25 — Sensor code without unused parts
Status: todo · Group: D (Newer and open drivers) · Size: S · Needs: laptop, one flash · From: M16.2

## Goal
Remove sensor variants and factory tests that this phone does not use.

## Steps
1. List which files under `/sys/class/sensors` the vendor library opens.
2. Remove the variants that are not built (`a96t3x6`, `sx9360`, other sensor types), then unused factory code.

## Done when
- [ ] Rotation, light, proximity and compass deliver values as before.
