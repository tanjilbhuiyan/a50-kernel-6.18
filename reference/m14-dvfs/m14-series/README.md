# M14 — performance and power-scaling series

Base `219427bb7` (M13.5 interim: A50 core + A73 idle integration), tip `b85e99654` (branch `a50-m14-gpu-ondemand`,
worktree `src/m14/g3d-counter-kernel`). Squashed diff: `m14-performance.patch` (15 files, +1002/-26).

## What it contains (28 commits, in order)
1. **ACPM DVFS protocol + Exynos9610 ACPM clock driver** (`ad9a31f55`, `a63907bef`, `ef4a58a4a`, `a85719fe8`,
   `415ab14e1`, `f506fe6fa`, `a260bedf5`): channel-0 DVFS requests in stock word format, 10 ACPM clock domains
   (mif/int/cpucl0/cpucl1/g3d/intcam/cam/disp/aud/cp), the Exynos9610 dynamic **FVP plugin load + attach** that owns the
   DVFS channels, a non-zero placeholder rate before the first accepted request, and byte-length transfers.
2. **CPU OPP tables + ARM PMUs** (`d9b7451c7`) and the **FVMap-derived `opp-microvolt`/`opp-microwatt`** (`3d9d14a15`)
   with **frequencies in hertz** (`e77d1fcc7` - the earlier kHz value made every ACPM request 1000x low).
3. **Thermal**: stock CPU limits in the DT (`beffb002e`), the `step_wise` fixed-state release fix (`209fb6483`) so a
   fixed cooling state follows its own trip, and stock's explicit BIG `sustainable-power = <2000>` (`ee4a99411`).
4. **GPU**: FVMap G3D OPP table on the **ACPM G3D clock** (`ccfe86cff`), 64-bit `opp-hz` (`3978de3ca`), the DDK's OPP
   regulator plumbing removed (ACPM owns the voltage, `0b2fd906d`), `MALI_DEVFREQ` enabled in the compat layer.
5. **Memory bus**: `exynos-bus` MIF as a **passive devfreq device** driven by the GPU OPPs through `required-opps`
   (`cffde9aa8`, `drivers/devfreq/exynos-bus.c` +1 line for the DT phandle), so G3D 260/683/1053 MHz requests MIF
   1014/1539/2093 MHz.
6. **Diagnostics (TEST ONLY, not for publication as features)**: ACPM table/FVMap dumps (`04db036f3`, `2c86fe407`,
   `96907eafb`, ...), the kbase G3D cycle-counter probe (`1ef401add`, `8828a5670`), the MIF/INT top-OPP bandwidth test
   (`149cc00c8`) and the `simple_ondemand` upthreshold 70 % experiment (`b85e99654`).

## Evidence this series produced
- CPU: all 28 stock levels verified; short SHA-256 benchmarks **beat stock** (4.4 % one A73, 6.7 % A53+A73); offscreen
  Vulkan matches stock (Mali-G72, Vulkan 1.1.131, 57 extensions, 4096/4096 pixels).
- Thermal: stock 80 C -> 2080 MHz BIG cap and 76 C release observed under real load; LITTLE caps emulation-verified.
- GPU: 260.0/682.5/1053.1 MHz measured by the kbase cycle counter; **automatic** GLES 498.59 fps vs stock 375.05 (+33 %),
  sustained soak median 395.4 fps (+5 %), p90 491.7 (+31 %), 0 GPU/SysMMU faults, idle return to 260/1014 MHz.

## Not in this series / open
- The 70 % GPU threshold is a test value (stock Mali uses its own `Interactive` governor); shipping it is an owner decision.
- INT/DISP/CAM/AUD bus votes (their devfreq links), on-screen Vulkan presentation, interactive UI parity and the S3-S9
  regression sample are open in M14.4.
