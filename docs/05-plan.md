# 05 — Plan: milestones, tasks, Definition of Done

Order is strict: a milestone starts only when the previous DoD is met and
logged. Tickets for the current and next milestone live in `tasks/` (index: `tasks/README.md`). Each task produces evidence in `log/` and, where relevant, a commit.

Exception (2026-11-01, owner): the phone is in daily use, so the host-only
tasks **M1.1** (reproduce baseline 4.14 build) and **M1.2** (ACK 6.18 GKI
build) may run before M0 is done. Every task that touches the phone still
waits for M0's DoD.

## M0 — Baseline locked and measured
Tasks
1. Complete the baseline function checklist (`02-baseline.md` gaps): audio
   playback/record, BT pairing, GPS fix, call + SMS, suspend counters.
2. Install a root SSH key on the phone (owner runs one sudo command).
3. Resolve or document the USB-C PD detection workaround as standard procedure.
4. (Added 2026-11-02, owner) Diagnose why baseline audio fails (kernel vs userspace)
   before M1.3, because M0.2 found speaker/mic/call voice dead on the baseline and
   M1.3 cannot capture the audio HAL's ioctls until we know why (`tasks/M0.4-…`).
   Baseline suspend failure is recorded but not diagnosed here.
   Outcome 2026-11-02: playback = userspace config (fixed upstream-side, see restore
   step 5 in `docs/02-baseline.md`); suspend started working with the same fix.
5. (Tracking only, added 2026-11-02, owner) Microphone captures no voice on the
   baseline: `tasks/M0.5-mic-capture-defect.md`, handled by the UT-image session, does
   not block M1.3.
DoD: `log/` has a dated baseline checklist with ✅/❌ per S3–S9 item; root SSH works;
the baseline audio failure is classified as kernel, firmware, HAL or config (done: userspace config).

## M1 — Reproducible build + contract capture

The owner assigned a read-only retrospective review from M1 onward on 2026-12-05. The review runs alongside
implementation and records evidence, remaining limits, and proposed cleanup for the final integration pass.
[Review ledger](13-code-review.md).
Plan change (owner, 2026-12-25, "fix all 32 first"): the 33 ledger findings are fixed now, before M16.2 closes, instead
of in the final integration pass. Why: several protect the flash/restore path, backups and charging that every
later test depends on. Kernel fixes go on branch `a50-review-fixes` (on top of `a50-m16-sensors`); each finding's
disposition is recorded in the ledger's "Fix pass" section with its commit and the check that verifies it.
Tasks
1. Reproduce the baseline kernel from `src/samsung-a50-4.14-aa17rf2` in a
   container; produce an `Image` byte-identical to the one inside
   `baseline/…/boot.img` (the a50-halium author did this; method in that repo).
2. Clone ACK `android17-6.18` (https://android.googlesource.com/kernel/common,
   branch `android17-6.18`) into `src/ack-6.18`; build `gki_defconfig` for
   arm64 with clang + Rust in a container. Record toolchain versions.
3. Contract capture on the baseline (root): for each node in
   `03-kernel-contract.md` §2b, record opener process and ioctl numbers
   (ftrace `sys_enter_ioctl` filtered by fd/path, or bpftrace if available).
   Save to `reference/contract/`.
4. Verify on the phone: does S-Boot accept `Image.gz`? (flash a baseline
   boot.img repacked with Image.gz; one variable.)
5. Verify ramoops: add `ramoops` at 0xf9d10000/0x200000 to a baseline-kernel
   DT test or read `/sys/fs/pstore` as root after a forced panic.
DoD: byte-identical baseline Image; ACK 6.18 GKI builds; contract files exist
for mali, ion, fb/decon, abox, scsc, modem nodes; Image.gz answer logged;
pstore readable after reboot.

## M2 — First light on 6.18
Tasks (tickets in `tasks/`)
1. M2.1 A50 device tree for 6.18, first-light subset (cpus, psci, gic, timer,
   memory, reserved-memory incl. ramoops, simple-framebuffer @0xca000000).
2. M2.2 Minimal defconfig + tiny initramfs + boot.img (header v1, ≤ 57,671,680 B).
3. M2.3 DTB/DTBO partition images in the stock dt_table format (tool round-trips stock images).
4. M2.4 First light on the phone (flash BOOT, read the 6.18 log back after reboot, restore).
DoD (amended 2026-11-07, owner decision): a 6.18 kernel runs on the A50 and its
boot log (containing `Linux version 6.18`) is read back after a reboot from the
baseline (via the debug-snapshot log_kernel buffer / `/proc/last_kmsg`). Baseline
still restorable.
Why amended: the original DoD asked for pstore and framebuffer text. pstore was
replaced by the DSS buffer, the only readout that survives this phone's reboot
paths (log/2026-11-04-M2.4-diag-build.md, Tests 9-19). Framebuffer text is not
achievable before a display driver exists: the panel is command-mode and never
shows framebuffer writes (accepted M2.1 risk; moves to M7). M2.4 ran with the
STOCK DTB/DTBO and a diag kernel (MCT init skipped); booting with our own DT is
carried forward as open work.

## M3 — Storage + USB access
Tasks (tickets in `tasks/`; list changed 2026-11-07, see "Why" below)
1. M3.1 Boot with our own DTB/DTBO (reserve the debug-snapshot region, drop the unproven ramoops placement).
2. M3.2 Readout at any time (dump + reboot to Download mode on panic or after a delay).
3. M3.3 Exynos 9610 clock driver, only the CMUs that UFS and USB need.
4. M3.4 Exynos 9610 pinctrl data (backport).
5. M3.5 UFS storage, read-only (ufs-exynos 9610 data + PHY).
6. M3.6 USB device mode (DRD + PHY 9610 data, configfs gadget RNDIS + ACM; sm5713 role/VBUS minimal or bypassed; if the USB LDOs turn out to be the blocker, the minimum to read and then enable LDO12-14 through ACPM IPC, pulled forward from M4).
7. M3.7 Halium initramfs on 6.18: mount `/data`, telnet over USB (the M3 DoD).
Why changed (2026-11-07): M2 closed without our DT and without clocks/pinctrl
(the gap matrix had listed clocks and pinctrl under M2, but first light did not
need them). UFS and USB cannot work without them, and every later test needs a
readout that works after init. M3.1-M3.4 are those prerequisites.
Why changed (2026-11-08): M3.6 Test 3 (`log/2026-11-08-M3.6-usb.md`) put the USB switch on USB and left the controller running with no attach. The baseline powers USB from LDO12/13/14 (live `/sys/class/regulator`), and 6.18 has no PMIC access, so their state is unverified. On this phone PMIC access goes through the ACPM firmware (`s2mpu09_read_reg` -> `exynos_acpm_read_reg`, 4.14 `drivers/mfd/s2mpu09-core.c:53`), so the probe uses ACPM IPC and does not drive the SPEEDY bus. Read-only first; any PMIC write is a separate step with the owner's approval. The full PMIC/regulator work stays in M4.
Why changed (2026-11-09): M3.6 Tests 3-8 ruled out the suspects findable from source, and the D+ line never rises on 6.18 (`log/2026-11-08-M3.6-usb.md`). The baseline kernel has no `/dev/mem` and refuses all modules (`CONFIG_UH_LKM_BLOCK`), so M3.6 adds one diagnostic: a 4.14 test kernel (baseline source + a built-in read-only register dump), flashed to BOOT only with the usual rollback, to read the PHY and USB clock registers of a working phone. It is a measurement tool, never a replacement for the baseline.
DoD: Halium initramfs on 6.18 mounts `/data` and exposes telnet
`192.168.2.15` over USB from the laptop.
DoD evaluation (2026-11-10, owner accepted): met with a caveat. Halium's ramdisk contents are in the 6.18 kernel, `/userdata` is mounted read-only and telnet works over USB, set up by our diagnostic init. Halium's own `/init` has not run: it needs write access (`e2fsck -y`, `resize2fs`), so running it moves to M5.

## M4 — Core SoC
Tickets M4.1-M4.8 in `tasks/`. Tasks: all CPUs online, ACPM IPC, s2mpu09/s2mpb03
PMIC + regulators, power domains, TMU, PL330, I2C/PWM/keys, CPU frequency via ACPM DVFS.
Why changed (2026-11-10): "speedy bus" removed. PMIC access on this phone goes through the ACPM firmware (4.14 `drivers/mfd/s2mpu09-core.c:53`), proven read-only on 6.18 in M3.6 Test 4. All-CPUs bring-up made an explicit ticket; every 6.18 test so far ran with `maxcpus=1`.
DoD: all 8 CPUs online, thermal zones readable, regulators enumerated, no
warnings from missing supplies at boot. (cpufreq scaling removed 2026-11-10, see below.)
DoD evaluation (2026-11-10): met on the clean `a50-core` kernel (`log/2026-11-10-M4.8-integration.md`). Open, outside the DoD: real I2C freezes 6.18 (M4.4 blocked: S2MPB03, keys and PL330 untested); power domains are read-only.
Why changed (2026-11-10, owner decision): on this phone CPU frequency and voltage changes go through an ACPM firmware plugin that 4.14 sets up at boot and 6.18 does not (`log/2026-11-10-M4.6-thermal.md`). Without it there is no safe way to set CPU voltages, so cpufreq leaves the M4 DoD and the CPUs stay at the bootloader's frequency. M4.7 is deferred. Thermal is read directly from the TMU registers (read-only), not through ACPM. Power domains: read-only reporting in M4 (all 8 need secure-firmware calls to switch); control deferred to M12.

## M5 — Ubuntu Touch userspace boots (no hardware HALs yet)
Tasks: full Halium config (checker clean), AppArmor, loop, LXC; boot baseline
`ubuntu.img`.
DoD: systemd reaches multi-user; SSH over USB RNDIS; every `halium-check-kernel-config`
option that exists in 6.18 is set as wanted or replaced by its 6.18-native mechanism, the rest
listed with reasons; Android container may fail (expected until M6).
Why changed (2026-11-10, owner decision): the checker predates 6.18 (the working 4.14 baseline
scores 107 errors on it; `log/2026-11-10-M5.1-halium-config.md`), so "zero errors" cannot be
reached. The owner wants the checker goal revisited later.
Acceptance clarification (2026-11-10, owner approved following the test-4 review):
M5 may use per-boot `systemd.mask=` for rild, ofono, bluebinder and
a50-audio-route while hardware HALs are unavailable. Masks must be runtime-only,
recorded in the test evidence, with the rootfs unchanged. Systemd must actually
reach multi-user and running/degraded; remaining failed units still require review.
Mask removal (2026-11-10, owner): M6.4 re-tests without the masks; bluebinder goes in M9,
a50-audio-route in M10, rild/ofono in M11 (each milestone's DoD).
M6.4 result (2026-11-14): all four M5 masks were removed; Android and the real allocator
run, multi-user is reached and systemd settles degraded with zero jobs. Keep the units
unmasked through their hardware milestones. Three separate diagnostic power masks remain.
Power masks (2026-11-14, owner approved): `repowerd.service`, `a50-enable-autosuspend.service`
and `sleep.target` stay masked per boot until suspend is validated; they keep the untested kernel
from entering automatic suspend. M11's gate covers the M5 HAL masks only; these three are
removed in M12 (see the M12 DoD).
M5.3 result (2026-11-10): test 5 reached multi-user at 84.17 s and degraded
with zero jobs at 122/201 s; Android/device-helper failures reviewed and baseline
restored clean (`log/2026-11-10-M5.3-split-control-test5.md`).
M5 DoD evaluation (2026-11-10, M5.4): met under the accepted M5.1 checker
interpretation and runtime HAL masks. Root SSH over verified USB RNDIS on
6.18, settled systemd, clean restore; current checker differences match M5.1.
USB uses a one-boot usb-moded -f -r EnvironmentFile override; native charger/
role detection and overlapping legacy USB/DHCP helpers remain M12. Full evidence:
`log/2026-11-10-M5.4-usb-ssh.md`. M6 implementation result follows below.

## M6 — Android container + ION
Tasks: binder/binderfs, Rust ashmem, legacy ION ABI shim + Exynos heaps,
SysMMU, sync_file, wakelocks.
DoD: `sys.boot_completed=1` in container; `android.hardware.graphics.allocator@2.0-service`
running; ION allocations succeed (contract capture replay).
Result (2026-11-14): DoD met in M6.4 test 7. Real allocator registered over HIDL;
64/32-bit replay passed as Android's system user; vendor/protected storage and USB
preserved; stock restore/fsck clean. Runtime TEEGRIS action is deferred without fake
readiness. Only measured heap 0 is implemented; secure heaps/security HALs, legacy
task-profile migration and actual graphics DMA remain explicit limits. Three power
masks remain until M12 (owner approved 2026-11-14). TEEGRIS deferral: ADR-0004.
Evidence: `log/2026-11-14-M6.4-runtime.md`, `reference/m64-runtime/results.json`.

## M7 — Display + GPU (Lomiri UI)
Tasks: dpu20 DECON/DPP/DSIM + panel forward-port preserving ioctls; Mali kbase
r26p0 forward-port; G2D only if contract requires.
DoD: S2 (Lomiri visible, accelerated); 10-minute UI soak without GPU faults.
DoD evaluation (2026-11-18, owner accepted Option A): **met with limits** on the I4/S1 images (I0 kernel source,
ADR-0005/0006 runtime). Lomiri becomes READY at about 50 s and composites on Mali-G72 / GLES 3.2 through `a50-decon`
DMA scanout; Lomiri's own GLES compositing is accepted as S2's "equivalent" of glmark2 (no GL benchmark is installed).
S1 observed 668 s of READY session with 0 restarts, 0 failed units, flat dma-buf/fd/RSS and no GPU, SysMMU or fence
faults; kbase/ION/allocator/storage/USB regressions pass. Limits: light load (idle greeter, touch is M8), renderer-line
attribution inferred from timing, fixed 260 MHz GPU, no audio (ADR-0005) and no hardware codecs (ADR-0006).
Evidence: `log/2026-11-18-M7.5-i3-handler-startup.md`.

**Pending Vulkan parity check (owner request).** The [vendor contract](03-kernel-contract.md) lists Samsung's
`vulkan.universal9610` driver. Vulkan operation on the 6.18 port is unverified. Run the same Vulkan smoke test with
the stock vendor stack on 4.14 and 6.18. Confirm that the loader selects the hardware Mali-G72 device, compare the
reported API version and device extensions, and verify rendering by readback and on-screen presentation. Record any
regression and the corresponding kbase, SysMMU or display faults in the test log. The completed S2 result covers GLES.

Plan change (2026-11-18, owner approved): M7.5 adds a per-boot read-only overlay of `/etc/pulse/touch.pa` without
`module-droid-discover`, because the crash-looping Android audio HAL blocks PulseAudio (M7.5 I1/I2). I2 confirms
PulseAudio readiness but disproves the proposed handler-on-PulseAudio explanation; the handler/Lomiri blocker remains
under investigation. Overlay removed in M10. ADR-0005 and its I2 correction.
Plan change (2026-11-18, owner approved Option A): M7.5 I4 tests a per-boot read-only placeholder over
`libgsthybris.so`, because GStreamer's per-boot plugin scan stalls in Android OMX codec discovery (M7.5 I3) and blocks
the telephony handler and Lomiri. Removed when MFC/OMX works (M14). ADR-0006, accepted on I4 (handler and Lomiri ready, systemd running).

## M8 — Input: touch, keys, hall, vibrator
DoD: S3.
Plan change (2026-11-18, owner approved Option A): I2C (M8.1) runs with CMU_PERI left in the bootloader's state and the
controllers on a fixed clock at the measured PERI bus rate; registering the 6.18 CMU_PERI driver reproduced the M4.4
freeze (M8.1 T3). ADR-0007; CMU_PERI control moves to M12.
Plan change (2026-11-18, owner approved Option A): M8.2's "touch power follows the panel blank state" moves to M12,
together with the start-up empty-interrupt storm (the MSS100 holds INT low until the first touch; stock shows the same
early storm). Touch itself works (M8.2 P3r).
M8.5 S1 (2026-11-19): S3 touch/key delivery and an interactive ten-minute soak recorded, 58-patch public build
validated; M8 remains open for physical hall events and USB/memory follow-up. Power screen blanking remains
deferred to M12. See `log/2026-11-19-M8.5-input-integration.md`; no new acceptance exception.
DoD evaluation (2026-11-19, owner: "Close M8 now"): **met** (S3 = touch + power/volume keys, `docs/00-goal.md`).
M8.5 S1: owner-responsive touch UI, clean Volume Up/Down and Power key events, ten-minute interactive soak without
GPU/SysMMU/fence faults. Limits: power-key screen blanking waits for repowerd (M12); hall SW_LID/SW_MACHINE_COVER
devices probe and are registered with logind but no transition was exercised (no magnet/cover); vibrator works (M8.4).
Plan change (2026-11-19, owner approved "Close M8 now"): three open M8.5 items move to M12, because none is part of
S3: (1) hall transitions with a magnet or cover (repowerd's lid handling is unmasked there), (2) the intermittent USB
re-enumeration, which also occurs without keys (M8.3 K5/K6) and is a USB-mode issue under S5, (3) a controlled app
open/close memory-retention review (M8.5 S1 saw DMA-BUF 40 -> 92 -> 86 objects with variable apps).

## M9 — Wi-Fi + Bluetooth (SCSC)
DoD: S4 + S8. The M5 runtime mask of `bluebinder` is removed and multi-user is still reached.
Plan change (2026-11-20, owner chose native BlueZ; ADR-0008): Bluetooth reaches BlueZ through the SCSC `hci_dev`, not
the Android HAL + bluebinder. The bluebinder item becomes "Bluetooth works through BlueZ without bluebinder;
bluebinder disabled cleanly" (owner chose a built-in `systemd.mask=bluebinder.service`).
Plan change (2026-11-20, owner approved; ADR-0009): a per-boot runtime hook reads the factory Wi-Fi MAC and Bluetooth
address from a transient read-only EFS mount; the only exception to "never touch EFS", read-only.
DoD evaluation (2026-11-20): **met**. S4 (M9.3 W2s2/W3; M9.4 M9E2): WPA2 association, DHCP, SSH over Wi-Fi,
reconnect, rfkill off/on. S8 (M9.4 B2t, M9E2): owner's speaker paired, connected, A2DP tones heard by the owner,
reconnect. M9E2 ran Wi-Fi + Bluetooth + regression snapshot (input, display, userdata, 0 failed units) on one boot
with factory addresses; bluebinder masked and inactive. Limits: Wi-Fi tuning (power save, latency) open; stock
profiles bound to `swlan0` need a one-time reconnect on 6.18; regulatory domain stays world (`00`) as on stock.
Evidence: `log/2026-11-19-M9.3-wifi.md`, `log/2026-11-20-M9.4-bluetooth.md`.

## M10 — Audio (ABOX + TFA9872)
DoD: S6. The M5 runtime mask of `a50-audio-route` is removed and multi-user is still reached. The ADR-0005
PulseAudio overlay is removed and PulseAudio loads `module-droid-discover` with the ported drivers.
Done 2026-11-29 (`log/2026-11-26-M10.4-audio-integration.md`).
- The 32-bit Android services needed `CONFIG_COMPAT_32BIT_TIME` (also unblocks DRM, CAS, media.omx and
  camera_service).
- Plan change (2026-11-29, owner approved "Close, defer A2DP"): M10.4's regression check "Bluetooth A2DP still works"
  stays open and runs as C7 on the next boot with the owner's speaker. S8 itself passed in M9.4.

## M11 — Modem (modem_v1, mcu_ipc, shm_ipc)
DoD: S7. The M5 runtime masks of `rild` and `ofono` are removed and multi-user is still reached;
none of the four M5 HAL masks remains in the built-in command line (the power masks go in M12).
Plan change (2026-11-30, owner "work on it"): the M11.4 test exposed risk R13 — an intermittent ABOX SysMMU fault
storm (`IOVA_RDMA_BUFFER(2)`) whose unthrottled fault reporting stalls a CPU and panics the diagnostic build. M11.4
therefore also rate-limits the SysMMU fault report (`drivers/iommu/exynos-iommu.c`) so a storm keeps its context
instead of panicking, and continues the RDMA2 `hw_free` lifetime diagnosis on top of that fix. Owner decisions the
same day: uplink call voice is recorded as working (revisit only if a problem appears), and M11 closes after the
deferred A2DP C7 re-check (needs the owner's speaker) and the R13 fix are done.

Done 2026-11-30 (`log/2026-11-29-M11.1-modem-contract.md`, `2026-11-29-M11.2-modem-ipc.md`, `2026-11-30-M11.3-ril-ofono.md`,
`2026-11-30-M11.4-modem-integration.md`). S7 met with evidence: CP online, `cbd`/`rild`/`rild1` running, LTE
registration, outgoing/incoming calls with voice through the ABOX VSS path, SMS sent and received, `ofono`/`rild`/`a50-audio-route`
masks absent and `bluebinder` disabled by a runtime mask (built-in command line carries only the three M12 power
masks), multi-user `running` with 0 failed units, audio on the droid card, Wi-Fi association proven on the same stack,
stock restored and verified after every boot, publication profile `reproduce/m11-modem/` validated (DTB/I9 cpio/I9 init
equal the phone-tested build).
Plan change (2026-11-30 evening, owner): **M11 is closed before the A2DP C7 re-check**; the owner runs C7 with a
Bluetooth speaker at home as a post-M11 follow-up. **Done 2026-12-01** on the final M11 (S9) images — pass, owner heard
the tone through the paired speaker (`log/2026-12-01-post-M11-c7-a2dp.md`, `reference/m11-modem/m114c7s9c-*`). R13 mitigation merged
(rate-limited + deferred SysMMU fault report); the DSP-stop containment and the ABOX fault-worker print throttle are
carried into M12 with risk R13.


**Plan change (2026-12-03):** M12.7 system suspend cannot be tested as written — 6.18 has no Exynos CPU-PM/system-suspend
driver, the PSCI node is v0.1 (no `SYSTEM_SUSPEND`) and the downstream implementation needs `exynos-cpupm.c` +
`exynos-pm.c`/`exynos-powermode.c` + the ACPM subsystem (~3.7k lines) plus the stock DT `cpupm`/`idle-states` nodes.
Split proposed: M12.7a (cpupm + idle states, idle power), M12.7b (exynos-pm/ACPM, `mem` suspend + wake tests).
See log/2026-12-03-m12.7-suspend-scoping.md.

## M12 — Power: battery/charger, suspend, devfreq, USB modes
DoD: S5, and the S9 parts that do not need system suspend (charge state correct, battery level correct). The runtime
mask of `repowerd.service` is removed (blanking through repowerd); `a50-enable-autosuspend.service` and `sleep.target`
stay masked until M13, because system suspend and the C2/C3 idle states need the Exynos power-management port (plan
change 2026-12-05, owner decision: see **M13**). CMU_PERI is registered (validated mode) and the ADR-0007 fixed
PERI clocks are replaced by real clocks. CMU_CMGP is registered (validated mode) and the ADR-0010 fixed HSI2C3
clocks are replaced by real clocks. The touch controller is powered down while the panel is blanked and resumes on
unblank, and its start-up empty-interrupt storm is handled (or measured to match stock).
M12.3 done 2026-12-01. The five PERI I2C buses use the 66.625 MHz TOP divider. HSI2C3 uses CMGP I2C00 IPCLK and
PCLK at 99.9375 and 199.875 MHz. D1 verified the combined setup through the 900 s dump and stock restore. ADR-0014
keeps both shared TOP gates enabled and hardware automatic leaf gating active. Clock state across suspend is M12.7.
[M12.3 log](../log/2026-12-01-m12.3-cmu-peri.md) · [ADR-0014](decisions/ADR-0014-cmu-peri-cmgp-validated-automatic-mode.md).
Moved from M8 (2026-11-19): hall SW_LID/SW_MACHINE_COVER transitions verified with a magnet or cover; the intermittent
USB re-enumeration (M8.3, M8.5 S1 trace) diagnosed and fixed or dispositioned under S5; a controlled app open/close
cycle with a long idle tail shows DMA-BUF objects and Lomiri RSS returning to a stable level.
Plan change (2026-12-03, owner report): M12.6 also covers the **panel backlight interface**. On 6.18 no
`/sys/class/backlight` exists, so repowerd falls back to `NullBrightnessControl` and the brightness keys do nothing;
`a50-decon` gets a backlight device (DCS 0x51, the stock EA8076 brightness table, UI range 0-255 for v1, re-sent on
unblank). This is a stock regression (S10) surfaced during the M12.6 work, not a new feature.

Carried in from M11 (2026-11-30, owner decision): **R13 storm containment — ticket `tasks/M12.1-r13-storm-containment.md`.**
Done 2026-12-01 (ADR-0013 Accepted): the DSP-stop failure no longer unmaps a live ring (A), the SysMMU fault IRQ is
disabled and the master stalled past 1000 faults/s (E), both fault reports are per-callsite rate-limited, counted and
deferred, and `console=tty0` is gone (D). One muted injection boot validated it: a deliberate unmap produced one storm
report, 5 fault lines, no lockup/panic, machine alive to the 900 s dump; the A-path was validated (mapping kept on a
timed-out stop, cleared on reopen). Limit: the IRQ re-arm path is not exercised (audio dead after a storm until
reboot). `log/2026-12-01-m12.1-containment-boot.md`.
Tickets (2026-12-01): M12.1 R13 containment; M12.2 contract and stock baseline; M12.3 CMU_PERI/CMU_CMGP real clocks;
M12.4 battery/charger/fuel gauge; M12.5 USB-C role and USB modes (S5, re-enumeration); M12.6 blanking power (repowerd,
touch, hall); M12.7 system suspend and automatic suspend; M12.8 CPU DVFS/devfreq (disposition allowed, not a DoD line);
M12.9 integration, memory review and DoD. Wi-Fi power-save tuning stays outside M12 unless the plan is changed.

Plan change (2026-12-05, owner decision): **system suspend and the C2/C3 deep idle states move out of M12** into the
new M13. M12.7 built the prerequisite driver stack (cpupm 997 lines, the exynos64 cpuidle driver and the minimal A50
PMUCAL core sequences are in the tree and inert) and characterised three entry strategies, all failing: upstream
`cpuidle-psci` hangs; the raw state index is rejected ~31k times/s; the correct PSCI translation plus per-core PMU writes
locks the SoC up. The missing piece is Samsung's PMU/CAL stack (~10k lines plus ACPM), a milestone of its own. This is a
documented M12 limit: the phone is stable and functional without suspend/deep idle, with a higher screen-off drain.
Entry point `log/2026-12-03-m12.7-suspend-scoping.md`.

Plan change (2026-12-05, owner: "must be equal or better than 4.14"): **M12.10** added — `wlan0` stayed down in the
M12.9 regression boot (m129r) although WLBT came up; S4 is a regression until fixed, so M12 does not close without it.
**M12.8** (CPU DVFS/devfreq) moves to M14 (same ACPM firmware path as the GPU and devfreq domains). Parity register:
[`11-parity.md`](11-parity.md).
Plan change (2026-12-05, owner: "do M12.10, then start M13 and complete it, we will look M12.9 later"): M13 starts once
M12.10 is done, before M12.9's owner steps (S7 call/SMS with the phones apart, S8 A2DP, app open/close memory review).
Those steps run later, at the latest together with M13.7; M12 stays open until then.
Plan change (2026-12-26, parity rule S11): **M12.11** added — 6.18 cannot restart or power off the phone (no PSCI
SYSTEM_RESET/SYSTEM_OFF, no PMU handler). Stock can, so M12 does not close without it.
Plan change (2026-12-26): **M12.5** reopened for the SM5713 CC port (dead USB when the phone becomes the source). (2026-12-28): USB host for accessories added to it (parity P11, owner asked for all remaining work), done in `rzi`.
Plan change (2026-12-26): **M12.12** added, an 8 s stall at every start from the MMC PLL, found during the USB-C work.

**Plan change 2026-12-27:** M12.13 added (file transfer over USB). The comparison with the stock config for M17.4/M18.2 showed that the
function in the kernel contract was never ported; S11 needs a ticket for every gap.

## M13 — Exynos power management: PMUCAL/CMU-CAL, cpupm, exynos-pm/ACPM (suspend + deep idle)
Why: S9 requires **10 suspend/resume cycles** and screen-off drain comparable to stock. The Exynos CPU power
modes (C2/C3) and the stock PSCI v0.1 system-sleep sequence are needed. Early 6.18 offered only s2idle under
`mem`; the M13.2 attempt locked up and deep `mem` remains to be implemented.
DoD: 10 consecutive manual suspend/resume cycles with a recorded wake reason each; an incoming call and an SMS wake the
phone; automatic suspend with `a50-enable-autosuspend.service` and `sleep.target` unmasked and no `systemd.mask=` in the
built-in command line; C2/C3 idle evidenced by the cpuidle state usage/residency and a screen-off current close to
stock; display, touch, keys, UFS, USB, Wi-Fi, Bluetooth, audio (R13 containment in place) and the modem (call/SMS still
arrive) survive resume; no regression; stock restore verified.
Progress (M12.7 work, parked here): `drivers/soc/samsung/exynos-cpupm.c` (997 lines, adapted), the exynos64 cpuidle
driver (with the index -> DT `arm,psci-suspend-param` translation), the minimal A50 PMUCAL core/cluster sequences
(`exynos9610-cal-cpu.c`) and the DT `cpupm` node are in the tree and inert. Three entry strategies were tested:
upstream `cpuidle-psci` (hang), raw state index (31k rejections/s), translation + per-core PMU writes (SoC lockup:
`s3c-i2c`/UFS timeouts then a hard lockup before userspace). Remaining: Samsung's PMUCAL/CMU-CAL stack (~10k lines of
9610 CMU/CAL tables), `exynos-pm.c`/`exynos-powermode.c` and the ACPM client (DVFS/powermode handshake, `CON_REQ`).
Entry point `log/2026-12-03-m12.7-suspend-scoping.md`.
Tickets (2026-12-05): M13.1 contract + stock idle/suspend baseline; M13.2 s2idle suspend/resume now (6.18 already offers
`mem_sleep=[s2idle]`), RTC wake, PMU binding; M13.3 CPU power sequences in mainline `exynos-pmu` (gs101 model: upstream
`cpuidle-psci` + a CPU-PM notifier; inert); M13.4 route ADR (mainline model vs the downstream cpupm/PMUCAL port);
M13.5 deep idle C2/C3; M13.6 deep system suspend (`mem`) + wake sources; M13.7 device resume + call/SMS wake; M13.8
automatic suspend, screen-off drain vs stock, M13 DoD.
Route note (2026-12-05, owner goal "mainline-bound base"): mainline 6.18 `exynos-pmu.c` already supports gs101 idle and
hotplug with standard PSCI plus PMU writes from a CPU-PM notifier; stock 9610 has the same shape (PSCI `cpu_suspend`
from `cpuidle-exynos64.c` and `exynos_pm_enter`, PMU sequences from `exynos-cpupm`). The 9610 CPU sequences are small
(`pmucal_cpu_exynos9610.h`, 226 lines); the system sleep sequences are data (`pmucal_system_exynos9610.h`). The ~10k-line
CMU-CAL is a clock framework and is not expected to be needed. Default route: mainline model; the M12.7 port is the
fallback.
The owner accepted [ADR-0015](decisions/ADR-0015-exynos9610-idle-and-suspend-route.md) after C2 and the first A73
cluster-idle evidence. Continue with the S2MPU09 RTC alarm and external wake mask; port the stock system sequence
using its actual save/restore and clock dependencies.

Plan change (2026-12-08, owner approved): release M13.5 deep idle as an interim profile after validation.
Enable C2 on all eight cores and the tested A73 C3 route on the Galaxy A50. Keep the existing automatic suspend
masks. M13.6–M13.8 and G2–G4 retain their original acceptance criteria. The interim release does not close M13.
The stock trace and the consolidated `m13s17` result are recorded in the [M13.6 log](../log/2026-12-07-m13.6-deep-suspend.md#2026-12-08-stock-reference-14714-seconds-of-real-sys_sleep).

Plan change (2026-12-05, owner decision): **parity with stock 4.14 is required** — "this new kernel must be equal or
better than 4.14, so all features must work equally or better". The former M14 stretch list (camera, MFC, sensors,
GNSS, Waydroid) becomes required, and the gaps found in the parity audit (CPU/GPU/devfreq DVFS, microSD, headset,
flashlight, NFC, Wi-Fi performance, Vulkan, S1 cold boots) get milestones. Register: [`11-parity.md`](11-parity.md);
new success criterion S11 in `00-goal.md`. Tickets for M13–M18 are written now (owner request), not only for the next
milestone. Order: M13 → M14 → M15 → M16 → M17 → M18; M15.1 (read-only stock audit) may run at any time, like the
M1 host-only exception.

## M14 — Performance: CPU DVFS, devfreq, GPU DVFS, thermal throttling — **closed 2026-12-14 (with limits)**
DoD result: all lines met except the interactive UI-smoothness check (owner) and the unimplemented INT/DISP/CAM/AUD bus
votes; see [the close-out log](../log/2026-12-14-m14-closeout.md). CPU and GPU performance now **beat stock**.
Why: 6.18 runs the CPUs at the bootloader rate and the GPU at a fixed 260 MHz; stock scales LITTLE to 1.742 GHz and big
to 2.314 GHz (`energy_adaptive`) and runs devfreq on MIF/INT/DISP/CAM/AUD (`reference/m12-power/contract.md`). Without
DVFS there is no frequency-based thermal throttling. Firmware path: ACPM DVFS (channel 5, `fvmap`), shared with M13.3.
DoD: cpufreq scales between the firmware min and max on both clusters under `schedutil`; thermal throttling through
cpufreq cooling works under a sustained load; Mali runs on GPU DVFS; implemented devfreq domains follow load; CPU and
GPU benchmarks and a UI smoothness check are equal to or better than stock; Vulkan smoke test result recorded on both
kernels; no hang across load/idle cycles and the 900 s dump; stock restore verified. Only firmware-reported tables.
Tickets: M14.1 ACPM DVFS read-only tables; M14.2 CPU cpufreq + thermal throttling; M14.3 GPU DVFS + devfreq;
M14.4 performance parity + Vulkan + M14 DoD. (Absorbs M4.7 and M12.8.)

## M15 — Device parity: Wi-Fi performance, microSD, headset, flashlight, hall, NFC
Why: features that work (or may work) on stock and are not ported or not measured on 6.18 (`11-parity.md` G14–G17,
P3–P5).
DoD: every M15 row in `11-parity.md` is "equal" or "better" with evidence on both kernels, or carries an owner-approved
disposition (only allowed where stock itself does not work or has no Ubuntu Touch consumer).
Tickets: M15.1 stock parity audit (read-only); M15.2 Wi-Fi performance + profile migration; M15.3 microSD;
M15.4 wired headset + HFP; M15.5 flashlight + hall; M15.6 NFC.

## M16 — Sensors and GNSS
Why: stock runs `sensorfwd` on the sensor hub (`samsung,exynos-nanohub`, `contexthub`) and the GNSS HAL over
`gnss_if` (`samsung,gnss_shdmem_if`); neither is ported (`11-parity.md` G9, G10).
DoD: screen rotation, proximity blanking during a call and the light sensor work through the stock sensor HAL; a GNSS
fix outdoors through the stock HAL and `lomiri-location-service` (compare with stock in the same place); no regression.
Tickets: M16.1 contract; M16.2 sensor hub; M16.3 GNSS.

## M17 — Multimedia: MFC, camera, Waydroid
Why: stock has hardware video codecs (`vendor.media.omx`, MFC) and a working camera stack (fimc-is2: 2x5, 4ha, gc5035,
imx576, dw9808 actuator, sm5713 flash); the port ships Waydroid (`11-parity.md` G11–G13).
MFC: the ADR-0006 `libgsthybris.so` placeholder is removed once `vendor.media.omx` stays running.
DoD: hardware video decode in Ubuntu Touch and Waydroid; rear and front camera capture through the stock camera HAL
(Waydroid camera app at least, as on stock; the UT app crash UD4 is userspace); Waydroid starts and runs apps; no
regression.
Tickets: M17.1 MFC; M17.2 camera core + rear main sensor; M17.3 remaining cameras, actuator, flash; M17.4 Waydroid.

**Plan change 2026-12-27 (M17.2):** the JPEG encoder ("smfc", `/dev/video12`) is part of M17.2. The camera HAL processes a photo but cannot
save it without this block (`m_jpegEnc.create() fail`, image `rwv`). Encoder only: photos do not need the decoder, and the header parser of
the vendor decoder can write out of bounds; JPEG decoding stays open in `docs/11-parity.md`. The scaler (`/dev/video50`, photo thumbnails)
follows as a later item of M17.2; the HAL saves the photo without a thumbnail when it is missing.

**Work order 2026-12-27 (owner: "do them, follow your suggested order. dont ask before flash. complete all of them"):** Waydroid, then wide and
depth cameras; compressed swap (`rwr`); stock options (`rws`); file transfer over USB (`rwt`); scaler driver; power-off of idle camera, video and
JPEG blocks (G21) and the screen-off drain; deep sleep (M13.6 to M13.8). Then ACK `android17-6.18` to its newest patch level, then the Ubuntu
Touch 26.04 daily on the phone to its newest build. Loose ends last, then M18.

Plan change 2026-12-28 (owner): M13.6 to M13.8 are parked as known issue KI-01 (`docs/13-known-issues.md`); the work goes on with 6.18.70.

Plan change 2026-12-29 (owner): published pre-releases with a changelog and a check of every push, before M18.3; the hardware watchdog is switched on (G20);
then M13.6 is taken up again. The hands-on tests of `docs/14-remaining-work.md` follow in the next days.

## M18 — Final parity and project completion
DoD: S1 (10/10 cold boots on the published clean image), S10 and S11 met: the full `11-parity.md` checklist and the
`02-baseline.md` checklist pass on one final image set; a multi-day daily-use soak with battery drain equal to or better
than stock; the Halium config checker revisited (M5 owner request); publication final.
Tickets: M18.1 published image + S1 cold boots; M18.2 full parity regression + soak; M18.3 publication and handoff.

**Plan change 2026-12-31 (owner):** all remaining work of M12 to M18, the open review findings and the improvements are now 40 focus tickets, T01 to T40
([index](../tasks/README.md)). Goal and Definition of Done unchanged. Order: A, B, C, F, with the tests of group E in between.
**Same day, owner:** converting drivers to open ones is no priority and not part of the release. Working drivers stay, also Samsung's; missing or broken ones use an open driver if
one exists, otherwise Samsung's. The release needs 32 tickets; the 8 of group D come afterwards, if there is time.

**Addition 2026-12-31:** T41 (Wi-Fi address changes between starts), a small fault found during T12.

## Future candidates (not in project DoD; need an accepted ADR first)

| ID | Candidate | Earliest start | ADR |
|---|---|---|---|
| F1 | Newer Halium GSI (13 → 14 → 16) on the 6.18 kernel with the stock Android 11 vendor | after M7 DoD | `decisions/ADR-0003-newer-halium-future.md` (Proposed, deferred) |

## Project done
S1–S11 in `00-goal.md` met and logged (M18); baseline vs. new checklist diff
shows no regression and every `11-parity.md` row is equal or better.

## After project done
Continue with `10-after-kernel-plan.md` (owner decision 2026-11-19: our own
Ubuntu Touch build on 6.18). Its P0 (make the image fork self-contained) is
host-only and runs now in the UT-image session; it never touches the kernel
checkout or the phone. Blockers it works from: `09-ut-blockers.md`.
