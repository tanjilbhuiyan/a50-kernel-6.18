# T08 — Charger is detected at once
Status: todo · Group: A (Small fixes, then beta 2) · Size: M · Needs: laptop, one flash · From: M12.5

## Goal
Plugging in a charger shows "charging" within 2 s, today up to 30 s.

## Steps
1. Find out what the 30 s wait for (interrupt or polling).
2. Use the interrupt of the charger/Type-C chip.

## Done when
- [ ] 5 of 5 plug-ins under 2 s.
- [ ] Laptop and USB accessories still work.
