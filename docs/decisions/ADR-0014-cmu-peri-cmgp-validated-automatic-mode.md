# ADR-0014 — Register CMU_PERI/CMU_CMGP in a validated automatic mode that trusts the bootloader's gating

Status: **Proposed** (2026-12-01; step-1 outcome pending the owner decision — see "Measured outcome" below) · Supersedes: ADR-0007 (CMU_PERI), ADR-0010 (CMU_CMGP) · Ticket: M12.3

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
   clearing**) and **skips the CMU option-register write**: Linux never writes that register for this CMU.
2. The bootloader's global automatic gating and the hardware CLOCK_REQ handshake stay in charge. Linux only drives the
   gates it owns (`clk_prepare_enable`/`clk_disable` on the Q-channel gates), which is the same mechanism the
   bootloader already uses — gating happens only when the block is idle, not by hard-off.
3. CMU_PERI is registered first (M12.3 step 1): node `clock-controller@10030000` with a 0x10000 window and parents
   `oscclk` + `dout_cmu_shared0_div4`/`shared1_div4`; the five I2C buses (0, 1, 3, 4, 6) move from the ADR-0007 fixed
   clock (66.625 MHz) to their real gates `CLK_GOUT_PERI_I2C_n_PCLK`, whose rate must read **66 625 000 Hz** (the
   measured `dout_cmu_peri_bus`, also the stock parent of `GATE_I2C_n_QCH`). The `peri_bus_bootclk` fixed clock is
   removed.
4. CMU_CMGP follows in a separate boot (M12.3 step 2): a CMU_CMGP clock table (adapted from the mainline Exynos850
   driver plus the stock 9610 cmucal data) registered the same way, HSI2C3 on the real gates at
   99.9375 MHz / 199.875 MHz, fixed clocks removed.
5. The diagnostic hard/soft-lockup panic stays enabled for the test boots; the runner's automatic rollback is the
   safety net.

## Why not the alternatives
- **Manual mode (ADR-0007 behaviour)**: proven to freeze a CPU (T3); rejected.
- **Automatic mode with the option write**: the write is unverified on this SoC and would change global gating behaviour
  the bootloader set up; the bootloader already enables automatic gating, so the write adds risk without benefit.
- **Leave both CMUs to the bootloader (ADR-0007/0010)**: fails the M12 DoD (no gating, no suspend state saving).

## Consequences
- PERI (and later CMGP) clocks can be gated by Linux and can save/restore across suspend, which M12.6/M12.7 need.
- The option register stays bootloader-owned; a bootloader change of the global gating mode is not compensated by
  Linux (documented limit).
- Validation for step 1: a full boot with the I2C consumers on real clocks, `clk_summary` showing
  `dout_cmu_peri_bus` = 66 625 000 Hz and the gate states changing with use, touch/keys working, no lockup, the timed
  900 s dump complete. Rollback: revert the DT node + the I2C clocks (the runner restores stock regardless).
- A gate that Linux disables stays off only while the hardware handshake agrees; a consumer that needs its clock
  outside its driver (e.g. firmware poking an I2C bus) must keep the gate requested — the T3 lesson in gate form.

## Measured outcome of step 1 (2026-12-01)

- **B1 accepted candidate:** CMU_PERI registered under `/soc` in the validated automatic mode (no `GATE_MANUAL`, no
  option write); `dout_cmu_peri_bus` = 66 625 000 Hz, consumers work, no faults to the 900 s dump. The five I2C buses
  stay on the ADR-0007 fixed clock in this variant.
- **Moving consumers to the real clocks is not viable on this SoC (four attempts):**
  - B2, buses on `CLK_GOUT_PERI_I2C_n_PCLK`: stall at 0.061 s, RCU stall, hard LOCKUP on CPU5, panic (dump kept);
  - B3, buses on `CLK_DOUT_CMU_PERI_BUS`: boot fine but `of_clk_hw_onecell_get: invalid index 85` (onecell table 61);
  - B4, after sizing the table to 88: boot fine, but the divider id resolves to the `-ENOENT` placeholder → probes fail;
  - B5, buses on the gates with the gates `CLK_IS_CRITICAL`: silent pre-console hang (no USB, no dump).
  The 4.14 clock code never propagates enable up the chain; CCF does, and that is the remaining difference.
- **Consequence:** PERI clocks are registered and visible in the clock tree, but **not gated or reprogrammed** by Linux;
  the consumer clocks remain the measured fixed rates. M12.6/M12.7 must not expect PERI gating across suspend.
- Optional follow-up (one boot): register a CMU-provided **fixed-rate** clock at 66 625 000 Hz (a `fixed_clks` entry in
  the peri CMU) and give the I2C consumers that, removing the DT fixed-clock nodes without touching a gate.
