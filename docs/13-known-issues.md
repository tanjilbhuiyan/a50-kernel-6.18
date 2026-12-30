# Known issues

## KI-01 Deep sleep (`mem`): wakes on the test image, not in a release yet

**2026-12-30, solved in the test image `saj`** (`log/2026-12-30-m13.6-marks.md`): three complete sleeps in a row, woken by the clock alarm, storage whole. Three causes, one after the other:

| Cause | Change |
|---|---|
| Both processor clusters went to sleep at their highest speed; the boot processor stopped at the wake-up | `opp-suspend` 1053 and 1456 MHz in the device tree, as stock |
| Storage link was left in HIBERN8 although the block loses power; DMA coherency was not set again | UFS level 5 for the system sleep, coherency at resume, as stock |
| Clock driver wrote to the display/audio block before the secure firmware had opened it again | access control restored directly after the firmware call |

**Still wrong:** with Wi-Fi or the modem on, the phone does not wake once the memory has been down in the sleep (8 of 8 runs, also with USB off in the sleep and without the marks); it restarts by the test guard.

Open besides that: wake by key and call, long sleeps, many cycles, current, a clean driver without the test code. Until then sleep stays masked and
the released images still have the problem below.

**Before 2026-12-30:**

Decision of the owner, 2026-12-28: parked for later R&D; **taken up again on 2026-12-29**. Affects M13.6, M13.7, M13.8 and parity G2 and G4.

**For the user:** the phone never enters deep sleep, so the battery drains faster with the screen off than on stock (164 mA on `rxj`). Everything else is not affected.
Automatic sleep stays masked. `echo mem > /sys/power/state` on an image with `exynos9610-sleep` makes the phone dark until Volume down + Power.

**State**

| Step | Result |
|---|---|
| Light sleep (SICD registers with the SYS_SLEEP call), wake by timer or clock alarm | works, also with oscillator or TCXO off |
| Full SYS_SLEEP register list | dark; the APM watchdog does not restart the phone; no log, because the key restart cuts the power |
| Light sleep with EXT_REGULATOR_SUB/MAIN (PMU 0x12c0/0x12c4) = 0 | APM does not return from its DVFS plug-in at memory-up, 6 of 6 runs which reached it |

Not a cure: stock's regulator durations, DVFS tables with the sleep message, CMU_TOP reset (one run). It is **not proven** that the full sleep stops at the same place.

**Lead, not proven:** the plug-in (APM 0xd7ac) programs the PLLs 0x12100100/120/140 again and waits for their lock without a time limit (0xc6d6, 0xc6e2, 0xc6ee).

**Later reading of the APM firmware** (2026-12-28, Codex, addresses checked again in the disassembly; nothing tested on the phone)
- The plug-in's argument 1 means "destination: plug in", not a sleep mode.
- Its early return looks at bit 0 of the AP registers 0x10440420, 0x10450004, 0x10540420 and 0x10550004.
- The deep path calls it again at 0xbe26 to 0xbe46 with the arguments 3 and 1; that call restores the memory clock. The light path does not have it.
- A marker without new code: the firmware writes its memory step to PMU 0x118609ac, bits 23 to 16 (function 0x11458). First check that the AP may read this register.
- Function pointers in the APM SRAM are probably loaded again at a restart, so a marker placed there would not survive one.

**Full sleep, 2026-12-30** (`log/2026-12-30-m13.6-marks.md`, three runs): the first trace. The chip wakes, CPU0 runs, rings the APM and gets its answer. The PLL waits above are
therefore not the cause in the full sleep. Third run: 0.2 s after the answer CPU0 had not even written the 7th register of the
boot firmware's clock steps (0x12101850). The stop lies between the ring and that write, not in Linux.

**Tests of 2026-12-29** (`log/2026-12-29-m13.6-callers.md`): the firmware really takes its deep path when the regulator signals are 0. The stop is not always in the plug-in; in 3 of 5
readable runs the chip woke completely and CPU0 did not come back although the APM was alive (best lead). Supplies and the APM's clock switch are not the cause. The light test with the regulator signals off is probably no
valid model of the full sleep.

**Where to go on**
- Newest first step: a restart out of the dark full sleep that keeps the memory, so that the firmware's log can be read. The older list:
- Kernel branch `a50-m13-sleep`, 82a4a9ec5 (`reference/m13-power/ryn-patches`), image `ryn`; tests: `tools/m13/sleep-tests/`, start with `stk.sh`.
- Log: end of `log/2026-12-27-m13.6-sleep-restart.md`. Firmware analysis files: `src/m13/apm-firmware-private/` on the laptop only, never in git.
- First step: mark the exact spot inside the plug-in (function pointers in the APM SRAM, test only), then find what the full sleep does there.
- An option for later: the light sleep as the normal sleep mode. Its power use and the wake by keys, calls and Wi-Fi are not measured.
