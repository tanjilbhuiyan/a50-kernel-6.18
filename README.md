# Galaxy A50 on Linux 6.18

An open effort to run **Ubuntu Touch 26.04 (Halium 11)** on the **Samsung Galaxy A50 (SM-A505F, Exynos 9610)** with a
modern kernel: Google's Android Common Kernel `android17-6.18` (Linux 6.18 LTS) instead of Samsung's 4.14. The stock
Android 11 vendor partition (`A505FDDS9CWA2`) stays unchanged; the new kernel has to provide what it expects.

Why: Samsung's 4.14.194 kernel is out of support, and every newer userspace needs shims for it (Ubuntu 26.04 `tar`
needs `openat2`, for example). Goal, success criteria and non-goals: [docs/00-goal.md](docs/00-goal.md).

> [!WARNING]
> **Experimental. Not for daily use.** Deep sleep and a GPS position are still missing, see
> [what remains, and stock against 6.18](docs/14-remaining-work.md). Testing flashes the BOOT and DTB/DTBO partitions, which can leave
> the phone unbootable until you restore it. The project never writes EFS, SEC_EFS, CPEFS, PARAM, the bootloader or the
> vendor partition, and its UFS write guard (below) enforces that in the kernel, but you use this at your own risk.
> SM-A505F only; no other A50 variant has been tested.

## Status

The phone runs Ubuntu Touch on 6.18: screen with GPU, touch, Wi-Fi, Bluetooth, sound, LTE, calls and SMS, charging,
memory card, wired headset, USB accessories, rotation, automatic brightness, front and rear camera, photo and video, flash, hardware
video codec, restart and power-off. Since
2026-12-28 it runs Linux 6.18.70. **To build this kernel yourself: [reproduce/current/](reproduce/current/README.md).** The matching
Ubuntu Touch image: [a50-ubuntu-touch, branch a50-618-daily](https://github.com/tanjilbhuiyan/a50-ubuntu-touch/tree/a50-618-daily).

| Milestone | What | State |
|---|---|---|
| M0-M3 | Baseline measured, first start of 6.18, storage and USB | done |
| M4-M6 | Processor, power rails, Ubuntu Touch and the Android container | done |
| M7-M8 | Screen, GPU, touch, keys, vibrator | done |
| M9-M11 | Wi-Fi, Bluetooth, sound, modem | done |
| M12 | Battery, USB, screen power, restart | mostly done; owner checks open |
| M13 | Processor idle, deep sleep | idle works; **deep sleep parked** ([KI-01](docs/13-known-issues.md)) |
| M14 | Processor and GPU speed | done, faster than stock in the measured tests |
| M15 | Memory card, flashlight, Wi-Fi speed, headset | done; headset buttons untested |
| M16 | Sensors, GPS | rotation and brightness work; **no GPS position yet** |
| M17 | Video codec, camera, Waydroid | codec, JPEG, camera and video recording work; Waydroid sound and photo untested |
| M18 | Final tests and publication | open |

**What remains, and stock against 6.18 in one table: [docs/14-remaining-work.md](docs/14-remaining-work.md).** Every gap in
detail: [docs/11-parity.md](docs/11-parity.md). Every ticket: [tasks/](tasks/README.md).
Current state and next action: [STATUS.md](STATUS.md).

Full plan with each milestone's Definition of Done: [docs/05-plan.md](docs/05-plan.md). Tickets: [tasks/](tasks/README.md).

## How the work is done

- **Evidence first.** Every claim cites a log, a command output or a source file; unknowns are marked "unverified".
- **One change per boot test**, recorded in [log/](log/) with input hashes, the result and the rollback check.
- **A known-good fallback before every flash.** The test runner flashes the test kernel, collects its log, restores the
  stock DTB/DTBO and the baseline 4.14 boot image, then checks the phone again.
  Workflow and recovery: [docs/06-workflow.md](docs/06-workflow.md).
- **Default-deny storage.** `A50_UFS_SAFE` in the UFS driver refuses every write command unless it is enabled, and then
  only inside the userdata partition. Each boot runs a self-test of the guard before any UFS traffic, and host tests
  check it against deliberately broken copies (`tools/m35/`, `tools/m52/`, `tools/m53/`).
- **Modern mechanisms first.** Where 6.18 offers a newer mechanism than 4.14 used (nftables, `CONFIG_LSM`, cgroup v2,
  mainline drivers), the port uses it.

## Kernel source

- **Build the current kernel:** [reproduce/current/](reproduce/current/README.md). After cloning, run
  `python3 -I tools/reproduce_a50.py --jobs 16`. It fetches fixed public inputs, applies all 332 patches and checks
  source tree, device tree and start-up files against the build that runs on the phone. No private input is needed;
  the device-tree partition images also need two files of your own stock firmware.
- **Older builds**, each from the commit that published it (scripts they check have changed since, so they refuse to run
  on the current commit): 6.18.33 with video codec `bc2f8d4` (`tools/reproduce_m17_video.py`), M13.5 idle `be605aa`, M11 modem `f8bdc57`, M10 audio `f67780f` and `9483297`, M8/M9 `55b74cf`,
  M6 `f68ca87`. Example: `git checkout be605aa && python3 -I tools/reproduce_m13_idle.py --jobs 16`.
- **Base:** [ACK](https://android.googlesource.com/kernel/common) branch `android17-6.18-lts`, commit `8591b9b10`
  (2026-12-22), Linux 6.18.70. Built with ACK's clang prebuilt `clang-r596125` and Rust 1.91.1.
- **A50 changes:** [patches/](patches/README.md), 332 patches that apply to that base in order. Where possible they extend
  the mainline Samsung drivers; Wi-Fi, sound, modem, sensor hub and Mali are Samsung's drivers ported to 6.18.
- **Config:** [reproduce/current/config](reproduce/current/config), the complete tested configuration.
- The working kernel tree is a local checkout (`src/`, not in this repository). `tools/export_patches.sh` regenerates
  `patches/` from it and checks that the series reproduces the branch exactly. Diagnostic and one-off test patches stay
  with their evidence under [reference/](reference/README.md).

Versions and what changed: [CHANGELOG.md](CHANGELOG.md) and the [releases](https://github.com/tanjilbhuiyan/a50-kernel-6.18/releases). They contain
source only; no prebuilt images are published.

## Repository layout

| Path | Contents |
|---|---|
| [docs/](docs/) | Goal, device facts, baseline and restore, [kernel contract](docs/03-kernel-contract.md), gap matrix, plan, workflow, risks, open questions, [decision records](docs/decisions/) |
| [tasks/](tasks/README.md) | One ticket per task, with acceptance criteria |
| [log/](log/) | One file per test session: what changed, what was flashed, the result |
| [reference/](reference/README.md) | Evidence: live device tree, vendor ABI captures, stock vendor extracts, dumps, exported kernel patches |
| [patches/](patches/README.md) | The clean A50 kernel patch series on top of ACK `android17-6.18` (GPL-2.0-only) |
| [reproduce/m6/](reproduce/m6/README.md) | Complete tested M6 diagnostic source/config, pinned dependencies and build instructions |
| [reproduce/current/](reproduce/current/README.md) | **Current kernel**: locked sources, config, start-up files and one-command build |
| [tools/](tools/) | Scripts that build, pack, test and produce the evidence, grouped by milestone |
| `baseline/` | Hashes and sources of the known-good 4.14 system; the images themselves are not committed |
| `src/` | Local kernel trees and build output; ignored by Git |

## Contributing

Issues and pull requests are welcome, especially from people with Exynos 9610 knowledge or an SM-A505F to test on.
Before working on something:
1. Read [CLAUDE.md](CLAUDE.md). It holds the project rules for everyone, human or AI assistant; the project is developed
   with Claude Code and Codex, and Codex starts from [AGENTS.md](AGENTS.md).
2. Read [STATUS.md](STATUS.md) and the ticket it names. A task that isn't in the plan needs a plan change first.
3. Record every phone test in `log/` with its inputs and its rollback result.
4. Don't commit device identifiers (serial numbers, IMEI) or proprietary images.

## License

The project is licensed under the [Apache License 2.0](LICENSE), with these exceptions:
- **Kernel code is GPL-2.0-only** ([LICENSES/GPL-2.0-only.txt](LICENSES/GPL-2.0-only.txt)), like the Linux kernel it
  modifies: the patch series in [patches/](patches/), the kernel snapshot in [reproduce/m6/](reproduce/m6/), every other `.patch` file under `reference/`, and the kernel
  modules in `tools/` that carry a `SPDX-License-Identifier: GPL-2.0` header. Device-tree files are kernel sources
  too: the `.dtb` files under `reference/` are compiled from this project's DT patches, and `reference/stock-dt/` holds
  Samsung's stock DTB/DTBO, built from Samsung's GPL kernel source, with decompiled `.dts` next to each.
- **Third-party material keeps its owner's terms.** This covers files taken from other projects, such as
  [reference/halium-check-kernel-config.sh](reference/halium-check-kernel-config.sh) from Halium, and extracts and logs
  of Samsung's stock firmware under `reference/` (for example `reference/stock-vendor/`), kept as evidence of what
  the kernel must provide.

## Related projects

- [Android Common Kernel](https://android.googlesource.com/kernel/common): the base kernel.
- [Halium](https://halium.org) and [UBports / Ubuntu Touch](https://ubuntu-touch.io): the userspace this port targets.
- The working 4.14 baseline (Samsung/FreshROMs Mint kernel with a50-halium patches) is described in
  [docs/02-baseline.md](docs/02-baseline.md).
