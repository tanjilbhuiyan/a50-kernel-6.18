# T12 — Phone wakes up with Wi-Fi on
Status: todo · Group: B (Deep sleep) · Size: L · Needs: phone, owner at the keys · From: M13.6, KI-01

## Goal
Find and remove the one reason why no wake-up arrives after the memory went down for the second time.

## Steps
1. One test each, in this order: without the restart guard; wake-up mask 0x0650 as stock; big-core order 0x2204 to 0x24a8 as stock.
2. If all fail: trace of the power chip compared with stock, before any other change.

## Done when
- [ ] 5 of 5 sleeps of 6 s with only Wi-Fi on wake by the clock alarm.
- [ ] Storage without errors after each.
