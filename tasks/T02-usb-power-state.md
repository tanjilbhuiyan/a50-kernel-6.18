# T02 — USB supply state stays true after an error
Status: done 2026-12-31 · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop, one flash · From: M12-R4 (High)

## Goal
When the charger chip refuses a command, the driver never claims that the USB supply is off (or on).

## Steps
1. `drivers/power/supply/sm5713_battery.c`: change the stored state only after the write worked.
2. `drivers/usb/typec/sm5713.c`: report source/host only after supply and role switch worked; retry after an error.

## Done when
- [x] T01 cases pass: 14 of 14, and 7 of 7 of the new `tools/review/sm5713_typec_unittest.py` (3 of 7 before).
- [x] Mouse or pendrive and laptop connection work as before on the phone.

## Result, 2026-12-31
Kernel 53951ea4a (supply) and 5c866ee5e (USB-C). Image `sal` (BOOT e125514e6c0aa1c2): 0 faults, laptop connection, charging, sound, storage as before.
The supply counts as on until the chip took the "off"; an overload is switched off again every second until it worked; a failed role switch is repeated up to four times.
Accessory test with the owner on `saq`: a USB drive plugged in twice, recognised about 3 s after plugging in and usable both times; after each removal the supply was off. No mouse was tested this time.
