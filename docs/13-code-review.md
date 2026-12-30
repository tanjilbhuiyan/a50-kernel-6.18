# 13 — Independent code and evidence review

The owner assigned Codex to review from M1 onward while DeepSeek implements and tests. This ledger records findings
for the final cleanup and validation pass. A closed milestone can have review findings. A passing host check covers
only the behavior it exercises. Changes to the kernel, test artifacts, or the phone belong to the implementation
workflow.

## Review basis and resumption

**Second pass, 2026-12-30.** [M1–M18 review and host evidence](../log/2026-12-30-m1-m18-review.md).
Against the actual `sac` and `saf` archives, **reopen M6-R1 and M11-R1 for release integration**.
The fixes in `tools/` remain valid. Both archives contain older copies. The second pass adds 13 findings,
including M16 receive bounds, SM5713 error handling and false passes in M18. Review these before publishing
another image or counting S1. This supersedes the December 25 disposition table where it differs.

- Initial outer snapshot `ebc7879` (2026-12-05), clean at entry. Source inspected includes historical `a50-core`,
  clean `a50-m12-wip` at `cb9f2a01e` (on top of M12.3 `22edfe8fd`), and M13 test `a50-m124-bat-test` at `1218e97c8`.
  The `m13n` preparation then landed in outer `267644b`. The M13 notes below include a review of its collector
  and build inputs. That commit also included the initial review ledger and plan pointer.
- Review priority: **High** can compromise working data, flash/restore verification, or a published artifact.
  **Medium** can mislead validation or break a supported path. **Low** is maintainability or provenance.
- Review levels are explicit below. Keep later generated changes under review by comparing their commits and pinned
  test inputs with this ledger. Carry unresolved findings forward by ID.

## M1 — Baseline, ACK build, ABI evidence and diagnostics

**Verified on saved artifacts.** Parsed the Android BOOT header and compared its kernel payload with
`src/a50-halium/out/Image`. They match byte for byte. The Image SHA-256 begins `6d000a98b274`, stock BOOT
`7d5855efd34e`, and the saved Kleaf Image `2be3a329c11b`. The M1.1 log records the four-job shim and the different
container digest. The identical repack reused the donor ramdisk. The M1.4 gzip bootloop is specific to the tested
packing and bootloader combination. LZ4 and the cause of the failure are unverified. The M1.5 log's final correction
attributes the empty baseline ramoops region to the baseline debug-snapshot clear path. The demonstrated crash-log
reader was Samsung `last_kmsg`. [M1.1](../log/2026-11-01-M1.1-reproduce-baseline.md) ·
[M1.4](../log/2026-11-04-M1.4-compressed-image.md) · [M1.5](../log/2026-11-04-M1.5-ramoops.md).

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M1-R1 | Medium | The saved plain-GKI recipe depends on a specific absolute workspace and an old Claude scratch directory for the `bc` shim. The clean-clone baseline instructions also omit the necessary CPU shim described in the log. Put stable workspace-relative recipes and the exact input checks beside both build records. A clean-room rebuild was not repeated in this review. [GKI recipe](../reference/ack-build/make-gki.sh#L3) · [M1.1 log](../log/2026-11-01-M1.1-reproduce-baseline.md) |
| M1-R2 | Medium | The ioctl summary resolves named commands with host `gcc` and matches vendor candidates by type and number alone. Generated numeric aliases and structure sizes can therefore differ for compat tasks or collide with another command. The table already warns about 32-bit audio. Preserve raw command values, record process ABI, decode against pinned target UAPI per device, and label aliases as candidates until checked. [Decoder](../tools/ioctl_summary.py#L81) · [ABI caveats](../reference/contract/README.md) |
| M1-R3 | Medium | `cap_ioctl.sh` takes the `m13` wakelock without releasing it and has no exit/signal cleanup. Only the host tracer PIDs are saved. The parser also silently skips lines it cannot parse. A local three-line sample confirmed that a complete call whose argument contains nested parentheses is dropped. Add deterministic cleanup, account for skipped records, and fixture-test the parser. [Capture](../tools/cap_ioctl.sh#L13) · [Parser](../tools/ioctl_summary.py#L23) |

## M2 — First light and image tools

**Verified on saved artifacts.** Both stock `dt.img` and `dtbo.img` pass the byte-identical round-trip command. Test
19's first-light result came from stock DTB/DTBO with diagnostic options and Samsung `last_kmsg`. The owner-amended
ticket records those limits and carries visible display output to M7. [First-light evidence](../tasks/M2.4-first-light.md#evidence).

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M2-R1 | High | The legacy `m22_build.sh` recursively deletes the caller-supplied output directory after normalizing its path. It can also rewrite the timestamp of a supplied init file and shares a fixed generated list path across invocations. Use an owned output tree, refuse unmarked paths, and stage build inputs per invocation. The deletion path was reviewed statically. [Build script](../tools/m22_build.sh#L7) |
| M2-R2 | Medium | `dt_table.py` round-trips the pinned stock images, but `build` constructs header plus entries directly regardless of `dt_entries_offset` and checks replacement FDTs only by magic. Python negative indices are also accepted. Make the supported layout explicit, validate complete FDT bounds, and reject invalid or duplicate slot selections before writing the output. [DT tool](../tools/dt_table.py#L44) · [Replacement path](../tools/dt_table.py#L130) |
| M2-R3 | Medium | `m22_pack.sh` uses the ignored sibling checkout's packer and writes the requested output before checking the BOOT byte limit. Verify the donor/tool pins, validate a temporary image before publishing it, and align this path with the pinned public packer. [Legacy packer](../tools/m22_pack.sh#L9) · [Public packer](../tools/reproduce_m6.py#L145) |
| M2-R4 | Medium | The shared preflight uses one predictable temporary output for all live checks and its hard-rescue check discards the verifier's status. It also requires the unrelated historical first-light build even for later tests. Keep the baseline rollback checks mandatory, validate the actual test artifacts, and keep live results invocation-local. [Preflight](../tools/m24_preflight.sh#L15) |

## M3 — Stock restore, readout and embedded ramdisk

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M3-R1 | High | The generic runner's `START_IN_DL` path skips all preflight checks, including the local rollback hashes. Its normal path checks an unrelated first-light image and prints the supplied BOOT hash without verifying it against a manifest. Several newer wrappers already verify manifests. Require local stock verification in both entry modes and put exact test input verification at the shared entry point. Keep explicit post-failure recovery ownership. [Runner](../tools/m32_run_test.sh#L17) · [M12 wrapper example](../tools/m12/run_m123_clocks.sh#L11) |
| M3-R2 | Medium | A successful rollback command can skip postflight if the output lacks the strings passed to `grep` at line 38. With `set -e` and `pipefail`, an informational filter terminates the runner. Record the flash exit code separately and make postflight execution independent of log formatting. [Runner](../tools/m32_run_test.sh#L34) |
| M3-R3 | Medium | Crash readout accepts the last matching banner pair without checking the expected image or test. It redacts named `key=value` patterns and its output header may imply wider coverage. Keep raw dumps local, verify run identity when a marker is available, and apply one publication redaction pass with deliberate allowlisted excerpts. [Reader](../tools/m32_read_618.sh#L7) |
| M3-R4 | High | The embedded ramdisk generator recursively removes its output directory before fully parsing the archive. It keys hardlinks only by inode and assumes each group has a nonempty payload. Its pinned donor build is covered by later publication hashes. For reuse, validate first, use a private staging directory and preserve full archive hardlink identity and empty groups. [Generator](../tools/m37/gen_embed_list.py#L15) · [Pinned caller](../tools/reproduce_m6.py#L101) |

## M4 — Core SoC

**Initial source and evidence review.** The historical `a50-core` integration combines the ACPM/mailbox, S2MPU09,
and read-only TMU drivers. M4.8 records eight CPUs, supplies, and thermal enumeration. Later uses of real I²C and
thermal/DVFS require their own evidence. The TMU checks the two-point calibration denominator and rejects empty trim,
and the regulator callbacks propagate ACPM read failures. [M4.8](../tasks/M4.8-core-soc-integration.md) ·
TMU source (`src/m12/clean-kernel/drivers/thermal/samsung/exynos9610-tmu.c`, line 92) ·
Regulator source (`src/m12/clean-kernel/drivers/regulator/s2mpu09-acpm.c`, line 41).

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M4-R1 | Low | `11a0a3f45`, `9766c0399`, and `1ce4dc3e8` bundle bindings, driver work, and DT/config changes in larger historical commits. S2MPU09 and TMU commits do not add schema files in those diffs. On clean export, audit today's schemas, split by subsystem and dependency, and run `checkpatch`, `dtbs_check`, and `W=1` with documented exceptions. Historical milestones need no history rewrite. [Engineering practices](12-engineering-practices.md#2-patch-and-branch-hygiene) |
| M4-R2 | Medium | Shared ACPM probe allocates resources and requests mailbox channels in one loop. Command-buffer allocation failure after a previous successful channel request skips the explicit channel cleanup used on request failure. The probe also returns the child-population result directly after all channels are acquired. Audit unwind and retry across both failures before increasing ACPM use for DVFS. This appears in the reused ACPM framework; check upstream before carrying a local change. Channel setup (`src/m12/clean-kernel/drivers/firmware/samsung/exynos-acpm.c`, line 545) · Probe continuation (`src/m12/clean-kernel/drivers/firmware/samsung/exynos-acpm.c`, line 638) |

## M5 — Userspace bring-up and userdata safety

**Re-ran host tests on the clean source.** `tools/m52/guard_unittest.py … 0x1c8700 0xee42ff` reported zero
wrong decisions on the real guard, and `tools/m53/sense_unittest.py` passed the split sense policy. The published
M11 config enables the guard and uses the tested userdata range. Tests cover branch decisions and the modeled SCSI
sense response; the phone's present partition layout and live I/O were outside this review. [Guard test](../tools/m52/guard_unittest.py) ·
[Sense test](../tools/m53/sense_unittest.py) · [Published config](../reproduce/m11-modem/config).

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M5-R1 | High | The old backup helper opens its final output with `wb` before verifying the transfer. An interrupted download or failed hash can replace an existing valid backup with an incomplete one. Stage separately, verify the byte count and both hashes, and publish only after success. [Backup helper](../tools/m52/backup_ubuntu_img.py#L33) |
| M5-R2 | Medium | The Halium flag generator silently treats an unmatched checker list as empty and tests whether a Kconfig name exists anywhere in the tree. Symbol presence alone does not prove ARM64 selection or the resolved value. Keep the owner-approved legacy checker disposition, add a versioned 6.18 runtime contract, and validate the resolved config and actual behavior. [Generator](../tools/m51/gen_halium_flags.py#L18) · [M5.1 follow-up](../tasks/M5.1-halium-kernel-config.md#to-revisit-owner-2026-11-10) |

## M6 — Android container and allocator

**Initial review.** M6.3's replay proves the measured heap-0 workloads in both ABIs. Reserved/secure heaps, secure
services, and downstream consumer DMA remain outside that result. The current ION shim checks alignment overflow,
releases heap references, and installs the fd only after successful copyout. Both the reserved fd and the DMA-BUF
reference are released on copyout error. The mount wrapper verifies the stock vendor device,
uses `ro,noload`, and checks the userdata backing before the guest data binds. [M6.3](../tasks/M6.3-ion-heaps-sysmmu.md) ·
ION source (`src/m12/clean-kernel/drivers/staging/android/ion_compat.c`, line 16) · [Mount wrapper](../tools/m64/mount_android_safe.sh).

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M6-R1 | Medium | The mount wrapper stops on the first failure but leaves its earlier mounts in place. A failure after the vendor bind can cause the next service attempt to refuse that existing mount. Define per-invocation ownership and rollback for vendor, data, cache and tmpfs, then test a partial failure and retry. [Mount wrapper](../tools/m64/mount_android_safe.sh#L18) |
| M6-R2 | Medium | The reused ACK Exynos IOMMU probe accepts a failed `device_link_add()`. The provider then lacks the runtime-PM dependency it relies on, and release passes the missing link to `device_link_del()`. The A50 now uses this attachment path for DPU and ABOX. Check the corresponding maintained code before carrying a local fix, and verify failure unwind and link teardown before suspend sign-off. IOMMU probe/release (`src/m12/clean-kernel/drivers/iommu/exynos-iommu.c`, line 1463) · [DPU DMA evidence](../tasks/M7.2-display-pipeline-panel.md#progress) · ABOX DT (`src/m12/clean-kernel/arch/arm64/boot/dts/exynos/exynos9610-a50-sysmmu.dts`, line 66) |

## M7 — Display and Mali

**Host tests on `cb9f2a01e`.** Cancellation, format translation, mmap and scanout passed. The metadata test failed
to compile against the current display ioctl dispatcher because its blanking stub still returns `void` and lacks the
panel notifier definitions. This is a test-fixture failure. Vendor Vulkan remains separately tracked in M14.4.

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M7-R1 | Medium | `a50_copy_layer()` calls `dma_buf_end_cpu_access()` even when `dma_buf_begin_cpu_access()` failed. Separate begin failure from mapping failure; pair end only with a successful begin. Cover begin failure, successful begin followed by mapping failure, and normal release. Also review `iosys_map` handling for I/O-backed mappings on the fallback path. `a50-decon.c:653` (`src/m12/clean-kernel/drivers/video/fbdev/a50-decon.c`, line 653) |
| M7-R2 | Medium | The metadata harness extracts the wider ioctl dispatcher, so later blanking changes prevent the metadata checks from running. Repair the fixture against the clean tree and include it in the release host checks. [Metadata harness](../tools/m73/metadata_unittest.py#L42) |

## M8 — Touch and input

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M8-R1 | High | M8.2 says touchscreen firmware writes stay disabled. `melfas_mip4.c` still registers the writable `update_fw` attribute and calls the firmware updater when the requested firmware is available. Confirmed in both `22edfe8fd` and `cb9f2a01e`; the published M11 config enables the driver. Remove or explicitly disable the A50 write path and verify attribute exposure without exercising firmware writes. [Ticket](../tasks/M8.2-melfas-touch.md) · Attribute on reviewed source (`src/m12/clean-kernel/drivers/input/touchscreen/melfas_mip4.c`, line 1526) |
| M8-R2 | Medium | The M12.6 notifier added to the M8 touch driver clears `blanked` without checking whether `mip4_enable()` powered the controller on. On failure, the driver records an unblank while the IRQ remains disabled, and a later unblank skips the retry. Make the state update depend on success and cover a failed power-on during the M12.6/M13.7 regression. Enable (`src/m12/clean-kernel/drivers/input/touchscreen/melfas_mip4.c`, line 433) · Notifier (`src/m12/clean-kernel/drivers/input/touchscreen/melfas_mip4.c`, line 738) |

## M9 — WLAN and Bluetooth

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M9-R1 | Medium | The factory-address helper logs that EFS was unmounted even if `umount` failed. It also logs two reads before checking either result. Preserve the audited read-only mount and no-value logging, but add checked cleanup and distinguish absent values, fallback, and failed unmount. Apply the same mounted-resource pattern to M11-R1. [Address helper](../tools/m94/efs_addresses.sh#L17) |
| M9-R2 | Medium | The M12.10 log first attributed the failure to profiles, then showed that the port also compiled WPA3/SAE out. The fix reached the authentication path; successful autoconnect with the correct profile is pending. Keep SAE config and a real join/traffic run in the Wi-Fi regression matrix. [M12.10 evidence](../log/2026-12-05-m12.10-wifi-regression.md#step-3--wpa3sae-was-compiled-out-of-the-port-owner-finding-now-fixed) |

## M10 — Audio

The clean TFA9872 build explicitly excludes `tfa_cal.o`, which agrees with the recorded decision to preserve stored
calibration. The Makefile retains unused `CFLAGS_tfa_cal.o`; remove this when reviewing the remaining vendor build
flags. S6 playback/capture evidence and headset detection have separate coverage. Codec Makefile (`src/m12/clean-kernel/sound/soc/codecs/tfa9872/Makefile`, line 51) ·
[Audio closeout](../log/2026-11-26-M10.4-audio-integration.md).

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M10-R1 | Medium | Later R13 testing proves the ABOX storm is contained, but the recovery/re-arm path was unexercised and audio required reboot in the observed fault case. Carry an explicit recovery requirement and evidence into the suspend/resume review. [Containment log](../log/2026-12-01-m12.1-containment-boot.md#L89) |

## M11 — Modem and released build

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M11-R1 | High | The EFS RAM-copy helper counts successful copies but can leave an incomplete tmpfs in place after a copy failure; it also logs a successful unmount and exits zero after an unmount failure. The original mount requests `ro,noload`. Keep it read-only, check cleanup, distinguish missing files from failed copies, and withhold or discard the RAM snapshot when mandatory files could not be copied. [Modem helper](../tools/m11/efs_modem_copy.sh#L25) |
| M11-R2 | Low | All declared patch paths in the public locks exist locally. The M11 profile pins the 119-patch base `5f01dce95`, while newer integrated source exists in `cb9f2a01e`. Carry a clear tested-versus-published source map into the next publication and verify the clean export against its lock. No clean build was rerun in this review. [M11 lock](../reproduce/m11-modem/sources.lock.json) |

## M12 — Charging, USB, clock control and blanking

Source basis for charger findings is `sm5713_battery.c` in `cb9f2a01e`; it matches the file in test source
`1218e97c8`. The successful charge trace establishes normal behavior; the cases below were found by inspection.

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M12-R1 | High | Charger-limit writes in probe and watchdog writes in the worker ignore I/O errors. The worker can still attempt to enable the charge FET after a failed write. The disable helper also logs success without checking either write, and the status-register error shares the same bit test as valid status. Check/validate register input, fail closed before enable, handle inability to verify shutdown explicitly, and cover I²C errors with a simulated device. Charger worker (`src/m12/clean-kernel/drivers/power/supply/sm5713_battery.c`, line 227) · Probe (`src/m12/clean-kernel/drivers/power/supply/sm5713_battery.c`, line 466) |
| M12-R2 | High | The self-rearming charger delayed work has no cancellation path in the driver registered at line 495. Even with the driver built in, sysfs unbind can detach it. Cancel work synchronously before devres teardown and define/remove the FET and watchdog ownership on teardown, then verify lifecycle behavior in a controlled environment. Work (`src/m12/clean-kernel/drivers/power/supply/sm5713_battery.c`, line 239) · Driver registration (`src/m12/clean-kernel/drivers/power/supply/sm5713_battery.c`, line 495) |
| M12-R3 | Medium | D1 proves awake automatic leaf gating with the shared TOP gates held on. Sleep-time clock restore, charger watchdog handling across sleep, and USB role/re-enumeration after wake still need M13 evidence. Track these under the existing resume tickets. [ADR-0014](decisions/ADR-0014-cmu-peri-cmgp-validated-automatic-mode.md) · [Device resume](../tasks/M13.7-resume-devices.md) |

## M13 — Active idle and suspend work

`m13m` passed the 420-second test and the stock restore. CPU0 reached 93% C2 residency against stock's 92%, with
rejections reduced to about 12/s, while A73 residency and entry rates still differ from stock. The comparison is
screen-on and the test leaves deep suspend and screen-off current open. [Latest test](../log/2026-12-05-m13.3-pmu-notifier.md#m135-step-10-result-m13m-owner-present-flashed-2009-tickless-idle--c2-residency-equals-stock).

The local `m13m` and `m13n` resolved configs differ only in `CONFIG_A50_DIAG_DUMP_AFTER` (420 → 900).
Both manifests record the same source commit, DT image hash and embedded cpio hash. The built kernel and BOOT
hashes differ. This audit verifies the build inputs and collector behavior. [m13m manifest](../reference/m12-power/m13m-build-results.json) ·
[m13n manifest](../reference/m12-power/m13n-build-results.json).

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M13-R1 | Medium | Test-source `exynos9610_cpupm_setup()` ignores CPU hotplug and notifier registration return values while reporting registration success. The test-only register exercise and direct `ioremap` are still present. For the clean series, check and unwind setup, move resources to the agreed DT model, and keep experiments on the test branch. Test setup (`src/m12/bat-kernel/drivers/soc/samsung/exynos-pmu.c`, line 463) |
| M13-R2 | Medium | The 9610 notifier handles `CPU_PM_EXIT` and omits `CPU_PM_ENTER_FAILED`. Kernel CPU PM uses the latter to unwind previously notified callbacks after an enter failure. Verify whether that path should restore the 9610 sequence before relying on it for C3 and suspend. A live failure has not been reproduced. Notifier (`src/m12/bat-kernel/drivers/soc/samsung/exynos-pmu.c`, line 330) · CPU PM core (`src/m12/bat-kernel/kernel/cpu_pm.c`, line 108) |
| M13-R3 | Low | The `m13m` collector header still describes step 7 and four CPUs, and the unanchored `mct` dmesg count includes `systemctl` per the test log. Preserve the actual residency/IRQ measurements and use precise selectors and one shared collector in the later cleanup. [Collector](../tools/m12/collect_m13m.sh#L2) |
| M13-R4 | Medium | The `m13n` collector's `irq_sums()` emits one total per nonzero interrupt row, and `irq_row()` collapses the matched timer's eight CPU counters to one total. A two-row fixture confirmed the output is two row totals. The `cN` idle counters retain their per-core detail, but the IRQ vectors are needed to tie A73 wake rates to particular timers. Preserve CPU labels and IRQ names with raw snapshots, and compare counter deltas for each core. [Collector](../tools/m12/collect_m13n.sh#L14) |

## Fix pass (2026-12-25, Claude)

Owner: "fix all ... first" (plan change in `docs/05-plan.md`). All 33 IDs and the M10 Makefile note are dispositioned
below. Kernel fixes are on branch `a50-review-fixes` (`src/m14/gpu-ondemand-kernel`, on `a50-m16-sensors@705a85c9d`);
tool fixes are on `main`. Every kernel object was compiled with `W=1` (no new warning; one pre-existing
`-Wmissing-prototypes` in `sm5713_battery.c`), and checkpatch reports no style problem on the whole review diff
(sign-off and Change-Id are export-time). Host checks: fault-injection harnesses, sandboxes with stubs, and byte
comparison against the old tool where the output must not change. **No fix has run on the phone yet**; the integrated
image is `rvb` (`tools/review/build_rv.py`; BOOT `d8aca4c9…`, DT `e08a83c4…`, `log/2026-12-25-review-fix-pass.md`).

| ID | Disposition | Where | Check |
|---|---|---|---|
| M1-R1 | fixed | `2103e30` `reference/ack-build/make-gki.sh`, new `reference/baseline-build/rebuild.sh` | workspace-relative, private bc / nproc=4 shims, pin checks; syntax only, not rerun (as in the review) |
| M1-R2 | fixed | `2103e30` `tools/ioctl_summary.py` | raw request + ABI columns, `candidate:` / `ambiguous:` labels; tables in `reference/contract/v2-review/` |
| M1-R3 | fixed | `2103e30` `tools/cap_ioctl.sh`, `tools/review/ioctl_summary_unittest.py` | wakelock/tracer cleanup trap; parser joins unfinished/resumed (old version dropped 4,540 of 46,244 calls); fixture test |
| M2-R1 | fixed | `0a74f22` `tools/m22_build.sh` | output guard + lock + staged init; guard tested in an extracted print-only copy |
| M2-R2 | fixed | `e91d0a0` `tools/dt_table.py` | five real images round-trip identically; bad slots / truncated FDT refused; valid build = old output |
| M2-R3 | fixed | `e91d0a0` `tools/m22_pack.sh` | pinned packer, donor hash, publish after size check; m16q repack = `0f4dfeef…` |
| M2-R4 | fixed | `0a74f22` `tools/m24_preflight.sh` | private temp file, rescue verdicts kept; real pre-flight passes |
| M3-R1 | fixed | `0a74f22` `tools/m32_run_test.sh`, `tools/verify_test_inputs.py` | pre-flight + pinned inputs in both entry modes; unpinned dry run refused |
| M3-R2 | fixed | `0a74f22` `tools/m32_run_test.sh`, `tools/m13/chain.sh` | heimdall exit status recorded and required (87 recorded runs: no false error) |
| M3-R3 | fixed | `0a74f22` `tools/m32_read_618.sh` | banner must match the test image (proves the build line, not the exact image); MACs masked |
| M3-R4 | fixed | `0a74f22` `tools/m37/gen_embed_list.py` | parse first, staged, marker-guarded; byte-identical output on the m6 ramdisk |
| M4-R1 | done for new work | kernel `2041268b9` | checkpatch + `W=1` on all review commits; historical commits not rewritten (as the finding says). `dtbs_check` run 2026-12-28 (dt-schema 2026.12): the board file did not build alone, fixed in `rzl`; the rest is listed below |
| M4-R2 | fixed | kernel `428e3c040` | upstream 6.18.60 devres pattern adopted |
| M5-R1 | fixed | `ba54b50` `tools/m52/backup_ubuntu_img.py` | `.partial` + fsync + verified rename; failure injection |
| M5-R2 | fixed | `abbbb40` `tools/m51/` | strict list parsing; versioned contract `halium-6.18-contract.tsv`; `check_halium_config.py` in `build_a1` (m16q: 259 met, 30 dispositioned, 0 unmet; 1 `open`: `NFT_FIB_INET`) |
| M6-R1 | fixed | `ba54b50` `tools/m64/mount_android_safe.sh` | rollback trap; sandbox with failure injection |
| M6-R2 | fixed | kernel `837cfdf14` | NULL link unwinds earlier links; same bug in linux 6.18.60 (upstream candidate) |
| M7-R1 | fixed | kernel `bff535212` | begin/end pairing, iomem maps refused |
| M7-R2 | fixed | `0a74f22` `tools/m73/metadata_unittest.py` | fixture follows the current dispatcher; passes with its 4 mutants |
| M8-R1 | fixed | kernel `3ae904c2a` | flash path behind `TOUCHSCREEN_MELFAS_MIP4_FW_UPDATE` (default n): 0 `update_fw` strings in the object |
| M8-R2 | fixed | kernel `3ae904c2a` | failed power-on keeps `blanked` |
| M9-R1 | fixed | `ba54b50` `tools/m94/efs_addresses.sh` | checked umount, per-file states, values never logged |
| M9-R2 | **regression found** | `tasks/M12.10`, `docs/11-parity.md` G1, `tools/review/build_rv.py` | SAE was enabled only in the M12 builder; every m14–m16 build (m16q too) had it off. Re-enabled in `rvb`; regression check added to M12.10 |
| M10-R1 | tracked | `tasks/M13.7-resume-devices.md` | acceptance item: ABOX re-arm exercised, audio back without reboot |
| M10 note | fixed | kernel `1e67851dd` | unused `CFLAGS_tfa_cal.o` removed |
| M11-R1 | fixed | `ba54b50` `tools/m11/efs_modem_copy.sh` | mandatory files, incomplete copy discarded, checked umount |
| M11-R2 | map below | this section | tested-versus-published source map |
| M12-R1 | fixed | kernel `715801da9` (+ `2041268b9` wrap) | fail closed on any charger I/O error; `tools/review/sm5713_unittest.py` 7 cases |
| M12-R2 | fixed | kernel `715801da9` | devres teardown cancels the work, then charger off |
| M12-R3 | tracked | `tasks/M13.7-resume-devices.md` | acceptance item: PERI/CMGP state, charger watchdog, USB role after resume |
| M13-R1 | fixed | kernel `1a3113bd5` | CMU_CPUCL1 from DT (`samsung,cpucl1-cmu`); checked setup with unwind |
| M13-R2 | already fixed | `a50-m16-sensors` | `CPU_PM_ENTER_FAILED` handled with `CPU_PM_EXIT` before this pass |
| M13-R3 | fixed | `cf31ac8` `tools/m12/collect_m13m.sh` | header as tested, anchored MCT selectors |
| M13-R4 | fixed | `cf31ac8` `tools/m12/collect_m13n.sh` | per-CPU labelled IRQ counts + raw snapshots; fixture |

**Tested versus published sources (M11-R2).** Published locks (`reproduce/*/sources.lock.json`) and their clean
sources: m6 `bd3fe49b2d2c`; m8 `e7a5bee84655` (70 patches); m10-a1 `c371ef348fb2` (77); m10-audio `7e7c6cd6c1e8` (99);
m11-modem `5f01dce95dee` (119); m13-idle `219427bb784e` (131), all on ACK base `d9a614fed`. Newest phone-tested
source: m16q, `a50-m16-sensors@705a85c9d` (`reference/m10-audio/m16q-build-results.json`), 72 commits after the M11
lock and **not published**. Built, not yet tested: `rvb`, `a50-review-fixes@2041268b9`. The next publication names
its tested image's `source_commit` from the build-results file and is accepted only after a clean export reproduces
that image's hashes.

**Also found during the pass.** `collect_m13n.sh` printed literal `%s` in `M13N_PROBE` (fixed in `cf31ac8`). The
public MAC scan of tracked files: 75 distinct values, all locally administered (gadget/RNDIS, DHCP), 0 vendor OUIs.

## Device-tree check, 2026-12-28

`make CHECK_DTBS=y exynos/exynos9610-a50-gpu.dtb`, 976 messages, no error that changes how the tree works:

- 829: vendor properties without a type (camera frequency tables, modem links, sound). They need a binding per vendor driver.
- 92: 57 kinds of nodes without a binding, all of them vendor drivers. New binding for the scaler added.
- About 50 real rule differences for a later mainline submission: pin group names (`sd2-*`), node names, `power-domains` in the CAM, ISP, G2D and MFC
  clock nodes, clock lists of CMU_PERI, compatible of the PMIC and the MCT fallback, `ranges` of the MIPI PHY node.
- Fixed: `exynos9610-a50.dtb` did not build on its own (two clock nodes were in a later file). The A50 tree has the same content as before.

All 202 commits of `a50-review-fixes` are in the current branch, except one that upstream 6.18.70 has itself. `W=1`: no warning in the seven drivers changed since `rzd`.

## Review handoff

The first pass spans M1–M13 and prioritizes shared build, recovery, and publication paths plus selected driver paths.
The review remains open for full commit-by-commit coverage. Resume against the next pinned source snapshot, starting
with the remaining M4 clock and regulator paths, M6 DMA-BUF tracking and mapping lifetimes, and the clean driver diffs.
Compare DeepSeek's new commits and test manifests against the ledger and update existing finding IDs when evidence
changes. The rollout checks include the M8 firmware-write discrepancy, M12 charger I/O and teardown, and the M13 PMU
failure paths. No phone session was used for these findings.
