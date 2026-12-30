# T03 — Flash can not stay on longer than 1.5 s
Status: todo · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop, one flash · From: M15-R1

## Goal
Repeated flash requests can not extend one long flash.

## Steps
1. `drivers/leds/flash/leds-sm5713-torch.c`: start the limit once per flash, need an "off" before the next one.
2. Check in the chip description whether the hardware has its own limit.

## Done when
- [ ] Laptop test with overlapping requests stops at 1.5 s.
- [ ] Torch and camera flash still work.
