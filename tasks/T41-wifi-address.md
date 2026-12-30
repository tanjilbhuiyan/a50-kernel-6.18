# T41 — Wi-Fi always uses the factory address
Status: todo · Group: A (Small fixes) · Size: S · Needs: laptop, one flash · From: seen on 2026-12-31

## Goal
The phone has the same Wi-Fi address after every start, so the router gives it the same number.

## Facts
- `a50-efs-addresses` passes the factory address to the driver at 14.9 s. At 17.1 s the vendor program `macloader` writes another one (`dmesg`, compared by fingerprint only).
- `wlan0` had the factory address in the start that was looked at. In other starts the phone got other numbers from the router, and once another fingerprint was measured. Supposition: a race between both writes.
- Probably `macloader` does not find `wifi/.mac.info`: the RAM copy of EFS holds only the modem's files.

## Steps
1. Show that `wlan0` really gets the other address in some starts.
2. Give `macloader` the factory address (file in the RAM copy) or keep the first value in the driver. EFS itself stays untouched.

## Done when
- [ ] Ten starts in a row with the factory address. The address itself is never written into logs or the repository.
