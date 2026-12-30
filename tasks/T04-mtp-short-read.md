# T04 — USB file copy loses no bytes
Status: todo · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop, one flash · From: M17-R1

## Goal
A short read in `f_mtp.c` never drops data.

## Steps
1. Keep the rest of a USB packet for the next read.
2. Report an answer that is too long as an error.

## Done when
- [ ] Laptop test: two small reads give the same bytes as one large read.
- [ ] Real copy is T32.
