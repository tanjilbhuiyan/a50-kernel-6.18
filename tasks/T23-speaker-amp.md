# T23 — Speaker amplifier with the mainline driver
Status: todo · Group: D (Newer and open drivers) · Size: M · Needs: phone, owner listens · From: M10.3

## Goal
Replace Samsung's TFA9872 driver (15,301 lines) with an extension of mainline `tfa989x`.

## Steps
1. First find out where the speaker protection runs (amplifier or sound processor). **No loud test before that is known.**
2. Add the TFA9872 to `sound/soc/codecs/tfa989x.c`; the vendor driver stays selectable.

## Done when
- [ ] Same loudness and clear sound for music, ringtone and call.
- [ ] Protection is proven to work, otherwise keep the old driver and record why.
