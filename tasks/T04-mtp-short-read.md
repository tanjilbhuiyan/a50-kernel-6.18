# T04 — USB file copy loses no bytes
Status: fixed in `san`, real copy is T32 · Group: A (Small fixes, then beta 2) · Size: S · Needs: laptop, one flash · From: M17-R1

## Goal
A short read in `f_mtp.c` never drops data.

## Steps
1. Keep the rest of a USB packet for the next read.
2. Report an answer that is too long as an error.

## Done when
- [x] Laptop test: two small reads give the same bytes as one large read.
- [ ] Real copy is T32.

## Result, 2026-12-31
Kernel 24b9f405b, test `tools/review/mtp_unittest.py`: 8 of 8 (old code 3 of 8). The rest of a packet is kept for the next read; more data than announced gives -EOVERFLOW.
Image `san` (BOOT 2b3dd26a07f2342c): 0 faults; idle states, USB-C roles, supply, charging, torch, GPS service, MTP, sound and storage as before (`parts.sh`).
