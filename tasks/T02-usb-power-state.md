# T02 — USB supply state stays true after an error
Status: todo · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop, one flash · From: M12-R4 (High)

## Goal
When the charger chip refuses a command, the driver never claims that the USB supply is off (or on).

## Steps
1. `drivers/power/supply/sm5713_battery.c`: change the stored state only after the write worked.
2. `drivers/usb/typec/sm5713.c`: report source/host only after supply and role switch worked; retry after an error.

## Done when
- [ ] T01 cases pass.
- [ ] Mouse or pendrive and laptop connection work as before on the phone.
