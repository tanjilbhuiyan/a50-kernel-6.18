# ADR-0014 — Register CMU_PERI/CMU_CMGP in a validated automatic mode that trusts the bootloader's gating

Status: **Accepted** (2026-12-01, owner approval conditional on the D1 pass) · Supersedes ADR-0007 and ADR-0010 · Ticket: M12.3

## Context
M12 needs CMU_PERI and CMU_CMGP as real clock controllers so their consumers can gate and save state (M12 DoD).
ADR-0007/0010 left both CMUs to the bootloader after M8.1 T3: the 6.18 Samsung CMU driver, registered with the usual
0x8000 register window, takes its **manual gate mode** — it sets `GATE_MANUAL` and clears `GATE_ENABLE_HWACG` on every
gate, so a gate whose value bit is 0 becomes hard-off; the I2C driver's `clk_disable()` after probe then hard-gated
`I2C_4_PCLK` and a CPU froze in initcalls (buddy hard-lockup detector).
The driver's automatic mode needs a 0x10000 window (`samsung_is_auto_capable()`), and in that mode it also writes
`CMU_OPT_GLOBAL_EN_AUTO_GATING` to the CMU option register — a write ADR-0007 called unverified on this SoC.
Measured bootloader state (M8.1 R1): CMU_PERI option `0x30000000` (global automatic gating), every PERI gate on, every
I2C Q-channel CLOCK_REQ=1. M10.3 B2C measured CMU_CMGP/APM: HSI2C3 IPCLK 99.9375 MHz, PCLK 199.875 MHz, gates on.

## Decision
Introduce a third mode, **validated automatic mode**:
1. `struct samsung_cmu_info` gains `bool trust_bootloader_gating`. When set and the node is auto-capable (0x10000
   window), `exynos_arm64_init_clocks()` takes the automatic path (**no `GATE_MANUAL`, no `GATE_ENABLE_HWACG`
   clearing**) and skips the CMU option-register write during clock initialization.
2. Firmware retains the global gating configuration. `samsung_auto_clk_gate_ops` reads gate state and has no-op
   enable and disable callbacks. CCF still enables and disables parent clocks; a parent registered in manual mode
   can write hardware even when the leaf uses those automatic-mode operations.
3. Register CMU_PERI at `clock-controller@10030000` with a 0x10000 window. The five I2C buses (0, 1, 3, 4, 6) use
   the **66 625 000 Hz** TOP bus divider, with its upstream gate held on. The PERI I2C leaf gates stay
   firmware-owned. B7 validated this arrangement.
4. Register the existing Exynos 9610 APM and CMGP tables. HSI2C3 takes the CMGP I2C00 IPCLK and PCLK at 99.9375 MHz
   and 199.875 MHz. Hold the shared TOP APM gate on so Linux clock clients cannot gate the firmware bus when they
   release their clocks. C1b verified the rates and C2 verified the consumer and speaker.
5. The diagnostic hard/soft-lockup panic stays enabled for the test boots; the runner's automatic rollback is the
   safety net.

## Why not the alternatives
- **Manual mode (ADR-0007 behaviour)**: proven to freeze a CPU (T3); rejected.
- **Automatic mode with the option write**: the write is unverified on this SoC and would change global gating behaviour
  the bootloader set up; the bootloader already enables automatic gating, so the write adds risk without benefit.
- **Leave both CMUs to the bootloader (ADR-0007/0010)**: fails the M12 DoD (no gating, no suspend state saving).

## Consequences
- The TOP PERI and TOP APM gates stay enabled through CCF. Hardware still gates the PERI and CMGP leaves
  automatically. D1 samples on the awake phone show the touch I2C leaf both enabled during IRQ activity and gated
  during an idle interval.
- Initialization depends on the firmware's automatic gating setup. Verify clock state and the effect of syscore
  save/restore during M12.7 suspend and resume. M12.6 covers touch power-down and the startup IRQ storm.

## Measured outcome of step 1 (2026-12-01)

- **B1 fallback:** CMU_PERI registered under `/soc` in the validated automatic mode (no `GATE_MANUAL`, no
  option write); `dout_cmu_peri_bus` = 66 625 000 Hz, consumers work, no faults to the 900 s dump. The five I2C buses
  stay on the ADR-0007 fixed clock in this variant.
- B2, buses on `CLK_GOUT_PERI_I2C_n_PCLK`: RCU stall, hard lockup, and panic. B5 repeated the leaf gate arrangement
  with `CLK_IS_CRITICAL` placed in the hardware flags argument, which truncated it to zero, and hung before console output.
- B3/B4 asked CMU_PERI for a divider registered by CMU_TOP. B6 fixed the provider and registered I2C-0 at 378 kHz,
  then hard-locked and panicked. The TOP bus gate in B3/B4/B6 had the same truncated `CLK_IS_CRITICAL` flag.
- B7 puts `CLK_IS_CRITICAL` in the TOP gate's CCF flags and retains the B6 DT. All five PERI adapters probed on the
  real divider, touch and volume worked, and the phone completed the 900 s dump.
  [Test log](../../log/2026-12-01-m12.3-cmu-peri.md).

## Measured outcome of APM and CMGP registration

- C1b matched the B2C clock rates with HSI2C3 still on its fixed inputs. C2 used both CMGP I2C00 clocks at the same
  rates. The owner heard the speaker tone, calibration matched stock, and the 900 s dump and stock restore passed.
  [Test log](../../log/2026-12-01-m12.3-cmu-peri.md).
- D1 combined the B7 and C2 changes. Both sets of rates and bindings stayed correct, touch responded, the touch leaf
  clock showed both hardware states, and the 900 s dump completed without kernel faults. The stock restore passed
  and userdata fsck was clean. [D1 log](../../log/2026-12-01-m12.3-cmu-peri.md#d1-combined-boot).
