# 2026-12-31, T12 deep sleep: state and handoff

Stopped on the owner's request; Codex looks at it next. Before this: `log/2026-12-30-m13.6-marks.md`. **Not solved.**
Phone: test image `sat` (912e1dbbe, BOOT 503278b332dda2f1, DT c3f40dfba059abb1), **not** the daily image `saq`. 0 faults, fsck clean, sleep.target masked. No test is running.

## Open fault

With Wi-Fi or the modem on, the phone did not come back once the memory had been down in the sleep: 16 of 16 runs on `saj`, `sak`, `sar` (13 in the older log, then `pos1` to `pos3`).

`pos3` against stock (`ours-sleep-ring-20261231-pos3.apml`, `stock-sleep-ring-20261231.apml` in `reference/m13-power`, decode with `apml.py`): 35 events are the same: memory off, chip off (irq 0x00800000)
9 ticks later, chip on, memory on for a user. At the second memory-off the chip-off event never comes; on stock it follows 10 ticks later, 7 of 7 times. The pause before it (ours 2.7 and 31 ms, stock 67 ms) is not the reason.

## Runs on `sat` today, only Wi-Fi on

| Run | Cable | Alarm | Wi-Fi may wake | Memory-off | Result |
|---|---|---|---|---|---|
| `sat1` | in | 6 s | yes | 0 | call refused (-95), Wi-Fi mailbox; no statement |
| `nc3` tries 1, 2 | out | 6 s | yes | 0 | Wi-Fi mailbox; no statement |
| `nc3` try 3 | out | 6 s | yes | **1** | **back, clock alarm** |
| `nc4` 12 tries | out | 14 s | yes | 0 | Wi-Fi mailbox 12 times; no statement |
| `sat2` | **in** | 6 s | no (`extra_wake_mask=0x20000`) | **1** | **back, clock alarm** |

- First two returns with Wi-Fi on and the memory down. `sat2` had the cable in, so **the cable does not explain them**.
- **They do not show that the fault is gone.** Only one memory-off each; the fault comes at the second. `echo mem` to the sleep call takes 5.4 s, so an alarm of 6 s leaves about 0.5 s of sleep.
- 5.0 s of that is one gap in `sat2`, ending with `s3c-i2c 13840000.i2c: timeout waiting for bus idle`. Which device, and since which image: not checked. "Slept 6 s" in the older logs is the clock's advance, not the sleep
  itself, so those sleeps may have been this short too: not checked.
- `sat` differs from `sar` only by printing 583 clock registers right before the call (and `pokec`, unused). Whether this (time, reads) or the short sleep lets it come back is open.

## Excluded

Marks in the clock chip; restart guard (failed without it too); wake-up mask 0x0650; fast cluster; the ten PMU register differences together, including USB off in the sleep. Setup list of stock (`pmucal_lpm_init`): the clock and
memory switches read back on 6.18 already have stock's values (TOP, CORE, MIF, CPUCL0/1 0x0850; 0x12200000; SYSREG 0x0108; 0x1044001c reads 0x3f07071f). SYSREG_APM and SYSREG_CORE 0x0104 read 0 while awake, but `lpmset.sh dg` sets them in every run. Not read: the MIF1 ones.

## Not valid or without data

- `nc2` on `sas`: the clock dump itself crashed (reads of CMU_FSYS 0x203c and up, CMU_MIF1). Do not sleep with `sas`; do not flash `boot-stock-apmlog3.img`.
- Stock clock values: `boot-stock-apmlog4.img` (f8651ac3f661c684) ran, but stock refused all 20 sleeps because wlan0 was down (armed too early). `stockapm.sh` now waits for wlan0; that change is untested.
- After a replug stock came up as charging only (1209:0afe) twice; after the restart the USB network broke with receive errors. The file was read later from 6.18.
- Cable out hung three times on 2026-12-27 on older images (`log/2026-12-27-m13.6-sleep-restart.md`), before later fixes.

## Suggested next steps, one change each

1. `sat`, cable in, Wi-Fi mailbox masked, alarm 14 s, guard 20 s: about 8 s of sleep, several memory-offs. Needs no hands. Back or restart decides whether the fault is still there.
2. If back: the same on `sar` (no dump) to see whether the dump hides the fault. If restart: `ours-cmu-sat-20261231.txt` against stock with `cmpcmu.py`, then the differences with `pokec`.
3. The 5 s I2C timeout on the way into the sleep, a fault of its own.
4. Units which keep power through the chip-off and were not compared: PMIC, the APM's own state, messages to the APM, memory controller.

## Commands

`sat` with mailbox masked: `PAD=165 bash $SP/fresh.sh NAME wifi hook-wlan.sh` (alarm 6 and guard 12 are fixed in `plain.sh`). Cable out: `NEED=2 GOOD=3 GUARD=20 PAD=165 nocable.sh NAME wifi 14 0 0 15 2 dg`, after it `nocable-get.sh NAME`.
Helpers: `tools/m13/sleep-tests` (`setup.sh` fills the scratch directory; `nocable*.sh`, `cmpcmu.py`, `hook-wlan.sh` are copied by hand). Memory-off count of the APM: physical 0x0203ff98.
Kernel: `src/m13/sleep70-kernel`, branch `a50-6.18.70-sleeptest`, driver `drivers/soc/samsung/exynos9610-sleep.c`.
