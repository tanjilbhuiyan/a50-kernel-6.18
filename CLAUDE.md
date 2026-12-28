# A50 kernel modernization: Samsung 4.14 → Android Common Kernel 6.18

Read this file first in every session, then `STATUS.md`, then the ticket it
names in `tasks/`. Work only on that ticket; do not start the next one early.

## Goal (one sentence)

Boot Ubuntu Touch 26.04 (Halium 11) on the Samsung Galaxy A50 (SM-A505F) with
a **6.18 LTS kernel** (Google ACK `android17-6.18`) carrying forward-ported
A50 drivers, while keeping the **stock Android 11 vendor partition** working
unchanged. Full definition: `docs/00-goal.md`.

## Where things are

| Path | What |
|---|---|
| `STATUS.md` | current milestone, last result, next action. Update at the end of every session |
| `docs/00-goal.md` | goal, success criteria, scope, non-goals |
| `docs/01-device.md` | verified device facts: board, partitions, boot chain, USB IDs |
| `docs/02-baseline.md` | the known-good system on the phone today and how to restore it |
| `docs/03-kernel-contract.md` | what the new kernel MUST provide: Halium config, vendor device nodes/ABIs, firmware |
| `docs/04-gap-matrix.md` | every enabled DT node → driver status in 6.18 → strategy |
| `docs/05-plan.md` | milestones M0–M18 with tasks and Definition of Done |
| `docs/06-workflow.md` | build / flash / test / recover loop and rules |
| `docs/07-risks.md` | known risks and mitigations |
| `docs/09-ut-blockers.md` | Ubuntu Touch side blockers/defects outside the kernel milestones (upstream port, cohort, device defects, independence, UT 26.04 status) |
| `docs/10-after-kernel-plan.md` | plan after the kernel: our own UT build on 6.18 (P0 now, P1–P6 after "Project done") |
| `docs/11-parity.md` | feature parity register: stock 4.14 vs 6.18; every gap has a ticket (S11, owner rule 2026-12-05) |
| `docs/12-engineering-practices.md` | mainline-first checklist, patch/branch hygiene, rebase cadence, mainline tracker, testing practice |
| `docs/14-remaining-work.md` | what remains besides deep sleep, and stock 4.14 against 6.18 in one table |
| `docs/13-known-issues.md` | known issues parked for later (KI-01: deep sleep does not wake) |
| `docs/decisions/` | ADRs (0001 base kernel, 0002 keep stock vendor, 0003 newer Halium — deferred, 0004 TEEGRIS runtime deferral, 0005 Android audio HAL deferral in PulseAudio — retired in M10.4, 0006 GStreamer hybris codec plugin deferral, 0007 CMU_PERI left to the bootloader with fixed PERI clocks, 0008 Bluetooth through a native BlueZ device instead of bluebinder, 0009 factory Wi-Fi/Bluetooth addresses from a transient read-only EFS mount, 0010 CMU_CMGP left to the bootloader with fixed HSI2C3 clocks, 0011 modem EFS files as a RAM copy from a transient read-only mount, 0012 hidden NV backup files added to that copy, 0013 ABOX fault-storm containment (A+D+E) — accepted 2026-12-01); a decision changes only through a new ADR |
| `tasks/` | tickets (one file per task) for the current + next milestone; index in `tasks/README.md` |
| `log/` | one file per test session (what changed, what was flashed, result) |
| `reference/` | evidence: live DT dump, gap matrix TSV, stock vendor extracts, measurements |
| `tools/` | scripts used to produce the evidence (re-runnable) |
| `baseline/` | known-good boot.img + ubuntu.img currently on the phone |
| `src/` | kernel trees: `samsung-a50-4.14-aa17rf2` (baseline source), `linux-4.14.194`, `linux-6.18.60` |
| `../backup/` | EFS/boot dumps, TWRP backup, rescue images (TWRP, vbmeta). Never modify |
| `../SAMFW.COM_SM-A505F_BKD_A505FDDS9CWA2_fac.zip` | stock firmware for full restore |

## Rules (non-negotiable)

1. **Evidence over assumption.** Every claim in docs cites a file, command
   output, or URL. Unknown = write "unverified", never guess.
2. **One variable per boot test.** Change one thing, flash, record in `log/`.
3. **Heimdall flashes BOOT, DTB and DTBO only** (≤ ~67 MB works; ≥ 800 MB fails on
   this host). DTB/DTBO go only through the test runner (`tools/m32_run_test.sh`, directly or via a wrapper), which
   restores stock DTB/DTBO and the baseline BOOT in the same cycle (owner approved
   2026-11-14). **Chain mode** (owner approved 2026-12-07, "yes, chain mode"): `tools/m13/chain.sh test TAG` may flash
   several 6.18 test images in a row without stock in between; `tools/m13/chain.sh stock` restores stock DTB/DTBO + the
   baseline BOOT with full verification (pre-flight, userdata fsck, calibration) at the end of every chain and after any
   hang or failure. Each flash still needs the owner's go right before it. Large images go through TWRP + adb + dd with
   read-back hash.
4. **A known-good fallback must exist before every flash**: `baseline/…/boot.img`
   (sha256 `7d5855ef…`). Recovery path is in `docs/06-workflow.md`.
5. **Never touch** EFS, SEC_EFS, CPEFS, PARAM, bootloader, or the vendor
   partition contents. The vendor partition is the contract, not our code.
6. **Scope discipline:** a task not in `docs/05-plan.md` needs a plan change
   (edit the plan, say why) before work starts. No drive-by refactors.
7. Root-only operations on the phone and every flash require the owner present.
8. Destructive host operations (rm of `../backup`, the firmware zip) are forbidden.

## Mandatory skills (every session, every AI tool)

Owner rule, 2026-12-15: **before any work in this project, read and follow these four skills** (they live under
`/home/bs01808/.agents/skills/`; load each `SKILL.md` at session start and re-read the relevant one when the work
touches it):

1. **`karpathy-guidelines`** - think before coding, simplest solution, surgical changes, goal-driven verified steps.
2. **`caveman-compress`** - the compression rules for memory/notes files when asked to compress one (never invent a
   compression without a filepath; the readable backup lives in the out-of-tree data dir).
3. **`linux-phone-porting`** - the binding bring-up protocol: evidence first, one variable per flash, falsifier before
   build, pre-flight, stock restore + verification, operator hands only where no channel reaches, physical-test
   envelopes, reconcile records before reporting.
4. **`reverse-engineer-anything`** - use for reading vendor artefacts (4.14 sources, DTBO, firmware, blobs, sysfs
   contracts) to establish facts before writing code.

Record in `STATUS.md` / the session log that the skills were loaded. Skipping them is a process defect, not a shortcut.

## Phone access (today)

- Ubuntu Touch over Wi-Fi: `ssh phablet@<phone-ip>` (key auth; DHCP, IP was 192.168.0.171).
- TWRP 3.7.1: `adb` over USB (Vol Down+Power → Vol Up+Power, cable in).
- Download mode: `heimdall` (power off, Vol Up+Vol Down while plugging USB).
- Laptop USB-C is detected as a PD charger in Ubuntu Touch → no adb/RNDIS;
  see `docs/02-baseline.md` "Known issues".
