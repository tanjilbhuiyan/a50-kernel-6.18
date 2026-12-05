# 13 — Independent code and evidence review

The owner assigned Codex to review from M1 onward while DeepSeek implements and tests. This ledger records findings
for the final cleanup and validation pass. A closed milestone can have review findings. A passing host check covers
only the behavior it exercises. Changes to the kernel, test artifacts, or the phone belong to the implementation
workflow.

## Review basis and resumption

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
[TMU source](../src/m12/clean-kernel/drivers/thermal/samsung/exynos9610-tmu.c#L92) ·
[Regulator source](../src/m12/clean-kernel/drivers/regulator/s2mpu09-acpm.c#L41).

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M4-R1 | Low | `11a0a3f45`, `9766c0399`, and `1ce4dc3e8` bundle bindings, driver work, and DT/config changes in larger historical commits. S2MPU09 and TMU commits do not add schema files in those diffs. On clean export, audit today's schemas, split by subsystem and dependency, and run `checkpatch`, `dtbs_check`, and `W=1` with documented exceptions. Historical milestones need no history rewrite. [Engineering practices](12-engineering-practices.md#2-patch-and-branch-hygiene) |
| M4-R2 | Medium | Shared ACPM probe allocates resources and requests mailbox channels in one loop. Command-buffer allocation failure after a previous successful channel request skips the explicit channel cleanup used on request failure. The probe also returns the child-population result directly after all channels are acquired. Audit unwind and retry across both failures before increasing ACPM use for DVFS. This appears in the reused ACPM framework; check upstream before carrying a local change. [Channel setup](../src/m12/clean-kernel/drivers/firmware/samsung/exynos-acpm.c#L545) · [Probe continuation](../src/m12/clean-kernel/drivers/firmware/samsung/exynos-acpm.c#L638) |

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
[ION source](../src/m12/clean-kernel/drivers/staging/android/ion_compat.c#L16) · [Mount wrapper](../tools/m64/mount_android_safe.sh).

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M6-R1 | Medium | The mount wrapper stops on the first failure but leaves its earlier mounts in place. A failure after the vendor bind can cause the next service attempt to refuse that existing mount. Define per-invocation ownership and rollback for vendor, data, cache and tmpfs, then test a partial failure and retry. [Mount wrapper](../tools/m64/mount_android_safe.sh#L18) |
| M6-R2 | Medium | The reused ACK Exynos IOMMU probe accepts a failed `device_link_add()`. The provider then lacks the runtime-PM dependency it relies on, and release passes the missing link to `device_link_del()`. The A50 now uses this attachment path for DPU and ABOX. Check the corresponding maintained code before carrying a local fix, and verify failure unwind and link teardown before suspend sign-off. [IOMMU probe/release](../src/m12/clean-kernel/drivers/iommu/exynos-iommu.c#L1463) · [DPU DMA evidence](../tasks/M7.2-display-pipeline-panel.md#progress) · [ABOX DT](../src/m12/clean-kernel/arch/arm64/boot/dts/exynos/exynos9610-a50-sysmmu.dts#L66) |

## M7 — Display and Mali

**Host tests on `cb9f2a01e`.** Cancellation, format translation, mmap and scanout passed. The metadata test failed
to compile against the current display ioctl dispatcher because its blanking stub still returns `void` and lacks the
panel notifier definitions. This is a test-fixture failure. Vendor Vulkan remains separately tracked in M14.4.

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M7-R1 | Medium | `a50_copy_layer()` calls `dma_buf_end_cpu_access()` even when `dma_buf_begin_cpu_access()` failed. Separate begin failure from mapping failure; pair end only with a successful begin. Cover begin failure, successful begin followed by mapping failure, and normal release. Also review `iosys_map` handling for I/O-backed mappings on the fallback path. [`a50-decon.c:653`](../src/m12/clean-kernel/drivers/video/fbdev/a50-decon.c#L653) |
| M7-R2 | Medium | The metadata harness extracts the wider ioctl dispatcher, so later blanking changes prevent the metadata checks from running. Repair the fixture against the clean tree and include it in the release host checks. [Metadata harness](../tools/m73/metadata_unittest.py#L42) |

## M8 — Touch and input

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M8-R1 | High | M8.2 says touchscreen firmware writes stay disabled. `melfas_mip4.c` still registers the writable `update_fw` attribute and calls the firmware updater when the requested firmware is available. Confirmed in both `22edfe8fd` and `cb9f2a01e`; the published M11 config enables the driver. Remove or explicitly disable the A50 write path and verify attribute exposure without exercising firmware writes. [Ticket](../tasks/M8.2-melfas-touch.md) · [Attribute on reviewed source](../src/m12/clean-kernel/drivers/input/touchscreen/melfas_mip4.c#L1526) |
| M8-R2 | Medium | The M12.6 notifier added to the M8 touch driver clears `blanked` without checking whether `mip4_enable()` powered the controller on. On failure, the driver records an unblank while the IRQ remains disabled, and a later unblank skips the retry. Make the state update depend on success and cover a failed power-on during the M12.6/M13.7 regression. [Enable](../src/m12/clean-kernel/drivers/input/touchscreen/melfas_mip4.c#L433) · [Notifier](../src/m12/clean-kernel/drivers/input/touchscreen/melfas_mip4.c#L738) |

## M9 — WLAN and Bluetooth

| ID | Priority | Finding and deferred follow-up |
|---|---|---|
| M9-R1 | Medium | The factory-address helper logs that EFS was unmounted even if `umount` failed. It also logs two reads before checking either result. Preserve the audited read-only mount and no-value logging, but add checked cleanup and distinguish absent values, fallback, and failed unmount. Apply the same mounted-resource pattern to M11-R1. [Address helper](../tools/m94/efs_addresses.sh#L17) |
| M9-R2 | Medium | The M12.10 log first attributed the failure to profiles, then showed that the port also compiled WPA3/SAE out. The fix reached the authentication path; successful autoconnect with the correct profile is pending. Keep SAE config and a real join/traffic run in the Wi-Fi regression matrix. [M12.10 evidence](../log/2026-12-05-m12.10-wifi-regression.md#step-3--wpa3sae-was-compiled-out-of-the-port-owner-finding-now-fixed) |

## M10 — Audio

The clean TFA9872 build explicitly excludes `tfa_cal.o`, which agrees with the recorded decision to preserve stored
calibration. The Makefile retains unused `CFLAGS_tfa_cal.o`; remove this when reviewing the remaining vendor build
flags. S6 playback/capture evidence and headset detection have separate coverage. [Codec Makefile](../src/m12/clean-kernel/sound/soc/codecs/tfa9872/Makefile#L51) ·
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
| M12-R1 | High | Charger-limit writes in probe and watchdog writes in the worker ignore I/O errors. The worker can still attempt to enable the charge FET after a failed write. The disable helper also logs success without checking either write, and the status-register error shares the same bit test as valid status. Check/validate register input, fail closed before enable, handle inability to verify shutdown explicitly, and cover I²C errors with a simulated device. [Charger worker](../src/m12/clean-kernel/drivers/power/supply/sm5713_battery.c#L227) · [Probe](../src/m12/clean-kernel/drivers/power/supply/sm5713_battery.c#L466) |
| M12-R2 | High | The self-rearming charger delayed work has no cancellation path in the driver registered at line 495. Even with the driver built in, sysfs unbind can detach it. Cancel work synchronously before devres teardown and define/remove the FET and watchdog ownership on teardown, then verify lifecycle behavior in a controlled environment. [Work](../src/m12/clean-kernel/drivers/power/supply/sm5713_battery.c#L239) · [Driver registration](../src/m12/clean-kernel/drivers/power/supply/sm5713_battery.c#L495) |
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
| M13-R1 | Medium | Test-source `exynos9610_cpupm_setup()` ignores CPU hotplug and notifier registration return values while reporting registration success. The test-only register exercise and direct `ioremap` are still present. For the clean series, check and unwind setup, move resources to the agreed DT model, and keep experiments on the test branch. [Test setup](../src/m12/bat-kernel/drivers/soc/samsung/exynos-pmu.c#L463) |
| M13-R2 | Medium | The 9610 notifier handles `CPU_PM_EXIT` and omits `CPU_PM_ENTER_FAILED`. Kernel CPU PM uses the latter to unwind previously notified callbacks after an enter failure. Verify whether that path should restore the 9610 sequence before relying on it for C3 and suspend. A live failure has not been reproduced. [Notifier](../src/m12/bat-kernel/drivers/soc/samsung/exynos-pmu.c#L330) · [CPU PM core](../src/m12/bat-kernel/kernel/cpu_pm.c#L108) |
| M13-R3 | Low | The `m13m` collector header still describes step 7 and four CPUs, and the unanchored `mct` dmesg count includes `systemctl` per the test log. Preserve the actual residency/IRQ measurements and use precise selectors and one shared collector in the later cleanup. [Collector](../tools/m12/collect_m13m.sh#L2) |
| M13-R4 | Medium | The `m13n` collector's `irq_sums()` emits one total per nonzero interrupt row, and `irq_row()` collapses the matched timer's eight CPU counters to one total. A two-row fixture confirmed the output is two row totals. The `cN` idle counters retain their per-core detail, but the IRQ vectors are needed to tie A73 wake rates to particular timers. Preserve CPU labels and IRQ names with raw snapshots, and compare counter deltas for each core. [Collector](../tools/m12/collect_m13n.sh#L14) |

## Review handoff

The first pass spans M1–M13 and prioritizes shared build, recovery, and publication paths plus selected driver paths.
The review remains open for full commit-by-commit coverage. Resume against the next pinned source snapshot, starting
with the remaining M4 clock and regulator paths, M6 DMA-BUF tracking and mapping lifetimes, and the clean driver diffs.
Compare DeepSeek's new commits and test manifests against the ledger and update existing finding IDs when evidence
changes. The rollout checks include the M8 firmware-write discrepancy, M12 charger I/O and teardown, and the M13 PMU
failure paths. No phone session was used for these findings.
