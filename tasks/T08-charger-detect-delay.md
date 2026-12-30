# T08 — Charger is detected at once
Status: solved since 2026-12-26 (`rvs`), confirm with the owner · Group: A (Small fixes, then beta 2) · Size: M · Needs: laptop, one flash · From: M12.5

## Goal
Plugging in a charger shows "charging" within 2 s, today up to 30 s.

## Steps
1. Find out what the 30 s wait for (interrupt or polling).
2. Use the interrupt of the charger/Type-C chip.

## Done when
- [ ] 5 of 5 plug-ins under 2 s.
- [ ] Laptop and USB accessories still work.

## Result
The ticket came from an old line of the index. The interrupt of the charger chip is used since `rvs`/`rvt` (3b80e7c9c, d65199188): plug reported after 0.08 s, charging after 0.2 s
(`log/2026-12-26-usb-udc-missing.md`). Open: the five plug-ins on the present image, together with the accessory test of T02.
