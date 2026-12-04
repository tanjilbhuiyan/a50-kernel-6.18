# 12 — Engineering practices for a mainline-bound base

Why this file: the owner wants the 6.18 kernel to be better than stock and the base for future work that eventually goes
mainline (`00-goal.md` "Design principles", 2026-12-05). These are the working practices that follow from that, plus
suggestions drawn from what went wrong or right in M0–M12. Rules in `CLAUDE.md` still win; anything here that changes a
rule needs a plan change.

## 1. Choosing how to implement a ticket (mainline-first checklist)

Before writing or porting a driver, answer in the ticket:
1. **Does mainline already support this IP block** (same or older version)? Search the 6.18 tree and current
   linux-next for the compatible, the register names and the IP name. If yes: add 9610 data to that driver.
2. **Does mainline solve the same problem on a related Exynos** (gs101, exynos850, exynos990, exynosautov9)? If yes:
   copy the shape (framework, DT binding style, locking), not Samsung's 4.14 code. Example: M13 idle uses the gs101
   `exynos-pmu` CPU-PM-notifier model instead of the downstream cpupm/PMUCAL stack.
3. **Is a vendor blob bound to a downstream ABI** (Mali kbase, ION, dpu20 ioctls, camera HAL)? Then port the minimum the
   blob needs, mark it downstream in the tracker (§4), and write down what the mainline path would be.
4. **Only then** port Samsung code, minimal, on 6.18 frameworks, with the reason in the ticket.

## 2. Patch and branch hygiene

- **Two layers per change:** the test branch (diagnostics, hooks, test DT) and the clean branch (what ships). The clean
  export is a step in every ticket's acceptance, not an afterthought (it already is for M10–M12; keep it).
- **Commit shape:** one logical change per commit; mainline subject style (`soc: samsung: exynos-pmu: add 9610 CPU PM
  sequences`); body says why; `Signed-off-by`. Binding, driver and DT in separate commits.
- **Checks before export:** `scripts/checkpatch.pl --strict` on every clean commit, `make dtbs_check` for the A50 DT,
  `W=1` build of touched files, no new warnings. Add these to the publication validator so they cannot be skipped.
- **DT bindings:** YAML schema for every new compatible; reuse existing properties; no `samsung,*` vendor property when a
  generic one exists.
- **No dead code in the clean branch:** inert experiments (e.g. the M12.7 cpupm port) stay on the test branch unless a
  ticket uses them.

**Suggestion — one kernel tree with topic branches.** Today the work is spread over several worktrees
(`src/m10/a2-kernel`, `src/m11/wip-kernel`, `src/m12/bat-kernel`, `src/m12/clean-kernel`, `src/ack-6.18/common`). For a
long-lived base, keep one clean integration branch (e.g. `a50/main`) plus per-area topic branches (`a50/pmu`, `a50/dvfs`,
`a50/scsc`, `a50/abox`, ...) that are rebased together. Each topic branch is then a ready upstream series candidate.

## 3. Staying current (base for the future)

- **Rebase cadence:** rebase the clean integration branch onto the newest ACK `android17-6.18` (and later the next LTS)
  at each milestone boundary (R12), never mid-milestone. Record the ACK commit in the reproduction profile.
- **Stable updates:** take LTS point releases through ACK; re-run the regression set (§5) after each rebase.
- **Config as fragments:** keep A50 options as a small fragment on top of `gki_defconfig` instead of a full defconfig,
  so rebases show real config drift.

## 4. Mainline tracker

Add a table (one row per driver/patch group) to the publication README or `docs/04-gap-matrix.md` with:
`area | our implementation | mainline status (in mainline / candidate / downstream-ABI-bound) | blocker to upstream`.
Update it in each milestone's integration ticket. Initial view from the parity work:

| Area | Status | Mainline route |
|---|---|---|
| Pinctrl, clocks (CMU), UFS, USB DRD/PHY, I2C, TMU, ACPM transport | candidate | 9610 data in existing mainline drivers (some 9610 pieces are already in newer mainline) |
| PMU / CPU idle / suspend (M13) | candidate | `exynos-pmu` 9610 data + notifier, `cpuidle-psci`, 9610 power-mode data |
| CPU/GPU DVFS, devfreq (M14) | candidate | ACPM DVFS clock provider + OPP + `cpufreq-dt`, `exynos-bus` devfreq |
| PMIC s2mpu09/s2mpb03 | candidate | `sec-core`/`sec-acpm` family |
| SM5713 charger / fuel gauge / Type-C / flash | candidate | MFD + `power_supply` + `typec` + LED-class-flash cells |
| microSD, headset (RT5665), NFC | candidate | `dw_mmc-exynos`, `rt5665`, `s3fwrn5` (to be checked) |
| SCSC Wi-Fi/BT | downstream | no mainline driver; keep upstream cfg80211/hci_dev interfaces only |
| ABOX audio DSP, modem (modem_v1/shm/mcu_ipc), GNSS IPC, CHUB | downstream | long term: remoteproc/rpmsg models |
| Display dpu20, Mali kbase, ION shim, MFC, camera | downstream-ABI-bound | bound to stock vendor blobs; long term: DRM/KMS, Panfrost (G72), V4L2 |

## 5. Testing practice

- **One regression set, reused.** Turn the M12.9 regression collector into the standard S3–S9 + parity collector that
  every milestone integration boot runs unchanged (same output keys), so results compare across milestones.
- **Parity measurements in pairs.** Every `11-parity.md` row is measured with the same script on stock and on 6.18.
- **Stock baseline refresh:** re-measure stock once per milestone for drifting values (battery, Wi-Fi throughput).

**Suggestion — one shared harness library instead of per-test copies.** Most harness failures so far came from copying
`run_*`/`collect_*` scripts per test: a runner naming a non-existent collector, tag substitution breaking image names,
the USB watch starting before the flash, an exact-match done marker that never matched, a stale `*_DONE` marker inherited
by later runners, `BUG:` matching inside `DEBUG:`, a missing post-panic fsck record. Put the common parts (flash via
`m32_run_test.sh`, USB watch, done-marker wait, fault/lockup patterns, persisted on-phone collector output, redaction,
fsck, publication) in one sourced library with tests, and keep per-ticket files to a short list of test steps.

**Suggestion — a phone lock.** Two sessions have touched the phone in the same period before (an M12.3 flash left the
phone on test images when a session ended). A lock file taken by the runner (holder, ticket, start time) and refused by
any other runner makes the one-session rule mechanical.

## 6. Quality goals beyond parity ("better than stock")

- Fewer out-of-tree hacks than stock: no `CONFIG_UH_LKM_BLOCK`-style lockouts, no debug-snapshot dependency in the clean
  build, no Knox/TZ debug drivers.
- Clean boot log: track the count of warnings/errors per boot in the regression set and drive it down.
- Security: keep upstream hardening options from GKI on unless a named consumer breaks; record each exception.
- Measured power: screen-off drain and suspend failure rate at or below stock (M13.8).
