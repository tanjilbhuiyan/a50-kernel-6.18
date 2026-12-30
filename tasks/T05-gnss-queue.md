# T05 — GPS queue uses one checked position
Status: fixed in `sao`, satellites under open sky open · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop, one flash · From: M16-R2

## Goal
The GPS driver checks and uses the same queue position.

## Steps
1. `drivers/misc/gnss_if/exynos9610-gnss.c`: hand the checked head from the space check to the copy.
2. Extend the queue test with a head that changes in between.

## Done when
- [x] Queue test passes.
- [ ] GPS service starts and the chip answers (checked). Satellites: none reported in the short check, see below.

## Result, 2026-12-31
Kernel 54fd0492f, test `tools/m16/gnss_unittest.py`. Image `sao` (BOOT e1b023d11c4eabb9): 0 faults; idle states, USB-C roles, supply, charging, torch, GPS service, MTP, sound and storage as before (`parts.sh`).
A 35 s position session on `sap` (same GPS code): the mailbox count rose from 3 to 452, 69 NMEA messages, 0 faults, but 0 satellite reports. The place of the phone was not recorded, so this neither proves nor excludes a fault; the check under open sky decides.
