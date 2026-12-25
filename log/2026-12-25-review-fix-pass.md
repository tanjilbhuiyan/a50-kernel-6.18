# 2026-12-25 Code-review fix pass (docs/13-code-review.md, all 33 IDs + the M10 note)

Skills loaded: karpathy-guidelines, caveman-compress, linux-phone-porting, reverse-engineer-anything.
Owner: "fix all 32 first" (the ledger has 33 IDs; plan change recorded in `docs/05-plan.md`).
Variable changed: none on the phone. Phone not touched (stock 4.14, restored 2026-12-17 after m16q).
Flashed: nothing.

## What was done
- Disposition of every ID: `docs/13-code-review.md` "Fix pass" (fix, commit, check per row).
- Kernel (branch `a50-review-fixes` on `a50-m16-sensors@705a85c9d`): `715801da9` sm5713 fail-closed + teardown,
  `3ae904c2a` MIP4 flash path opt-in + blank state, `bff535212` decon CPU-access pairing, `837cfdf14` IOMMU
  device-link failure (also in linux 6.18.60), `428e3c040` ACPM devres (= upstream), `1a3113bd5` PMU CMU_CPUCL1 from
  DT + checked cpupm setup, `1e67851dd` tfa_cal CFLAGS, `2041268b9` checkpatch wrap. `W=1` clean apart from one
  pre-existing prototype warning; checkpatch clean on the whole diff.
- Tools (main): `0a74f22`, `ba54b50`, `e91d0a0`, `2103e30`, `abbbb40`, `cf31ac8` (flash/restore path, dumps, EFS
  helpers, backup, mounts, packer, DT table, ioctl tools, Halium contract, idle collectors).

## Findings made during the pass
1. **WPA3/SAE compiled out in every m14–m16 build** (M9-R2). M12.10 set `CONFIG_SCSC_WLAN_SAE_CONFIG` only in
   `tools/m12/build_m1210c.py`; `src/m10/m16a-out` … `m16q-out` all have it off. Parity G1 corrected; regression
   check added to `tasks/M12.10-wifi-regression.md`; re-enabled in the review image (`rvb`).
2. Halium checker requests vs the resolved m16q config: 289 requests, 259 met, 30 dispositioned in
   `tools/m51/halium-6.18-contract.tsv`, 1 of them `open` (`NFT_FIB_INET`: `NFT_FIB_IPV4/6` off).
3. The first ioctl decoder dropped 4,540 of 46,244 captured calls (strace unfinished/resumed pairs); regenerated tables
   in `reference/contract/v2-review/` add 10 request rows and lose none.
4. `collect_m13n.sh` printed literal `%s` in its `M13N_PROBE` line.

## Review image rvb
`tools/review/build_rv.py rvb`: m16q config (`build_m16.configure('q')`, byte-identical deltas for every letter) +
`SCSC_WLAN_SAE_CONFIG/PWE`, on `a50-review-fixes`. Run path: `tools/m16/run_m16.sh STOCK_IP WIFI_IP rva` (accepts
`rv[a-z]`); the collector gained read-only `M16_RV_*` lines (SAE, charger errors, PMU/c2, IOMMU/ACPM, MIP4
`update_fw` absence, decon) and `M16_RV_EFS` (the helper's state lines; it never logs values).

- `rva` (2026-12-25): refused by `build_a1`'s runtime guard after the kernel build, "runtime cpio differs from M9E2".
  Cause: the only payload difference to m16q is `a50/m94/efs_addresses.sh` (the M9-R1 fix is embedded in the
  initramfs). No results file was written, so `rva` cannot pass `verify_test_inputs.py`.
- `rvb`: same, with the builder's explicit runtime opt-in (`A50_RUNTIME_LIST=src/m12/i10-runtime/initramfs.list`).
  Source `a50-review-fixes@2041268b9`. BOOT `d8aca4c9e36bf6bb…` (34,361,344 B), DT `e08a83c422624d7d…`, Image
  `dfd1b9eb56ebb1a7…`, cpio `7e924aac56e9833e…` (`reference/m12-power/rvb-build-results.json`). Checks: sm5713 harness
  7/7, Halium contract 0 unmet, config delta to m16q = `SCSC_WLAN_SAE_CONFIG` n→y, `SCSC_WLAN_SAE_PWE` →y,
  `TOUCHSCREEN_MELFAS_MIP4_FW_UPDATE` →n only; 0 `update_fw` strings in `melfas_mip4.o`; DTB has
  `system-controller@10800000` (`samsung,exynos9610-cmu-cpucl1`) and the PMU's `samsung,cpucl1-cmu`; boot and DT
  pinned (`tools/verify_test_inputs.py`).
- Not flashed. Proposed test: `tools/m16/run_m16.sh STOCK_IP WIFI_IP rvb` (runner restores stock DTB/DTBO + baseline
  BOOT in the same cycle). The same boot also runs the open M16.2 exact HAL-list check (`M16_SPECSHA`, `M16_HALLIST`).
