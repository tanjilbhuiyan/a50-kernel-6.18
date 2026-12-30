# T11 — Publish beta 2
Status: done 2026-12-31 · Group: A (Small fixes, then beta 2) · Size: M · Needs: laptop, one flash · From: M18.3

## Goal
Everybody can build the fixed kernel without deep sleep.

## Steps
1. Take the 7 patches of `reference/m13-power/sak-patches/kernel/` and T01 to T08 and T10.
2. Follow "publishing" in `docs/06-workflow.md`, with the corrected start scripts.

## Done when
- [x] A fresh clone builds the same kernel.
- [x] That image passes all normal checks on the phone.
- [x] Tag and changelog are public.

## Result, 2026-12-31
[v6.18.70-a50-beta2](https://github.com/tanjilbhuiyan/a50-kernel-6.18/releases/tag/v6.18.70-a50-beta2) = image `saq`, 345 patches. A fresh clone built the same source tree, configuration, start-up and device trees
(`log/2026-12-31-t02-t11-beta2.md`). Camera pictures were checked in a dark room only.
