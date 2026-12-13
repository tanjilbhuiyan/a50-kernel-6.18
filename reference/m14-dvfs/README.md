# M14.2 CPU energy model — recovered stock tables and units

## Where the stock numbers live
- Stock's energy model is `kernel/sched/ems/energy_table.c` (`fill_power_table`, `CONFIG_SIMPLIFIED_ENERGY_MODEL`):
  `power = coefficient * f[MHz] * v[mV]^2 / 1e9`, coefficients **450 (A53) / 870 (A73)**, and
  `cap = f * mips * 1024 / fastest_domain_f / fastest_domain_mips` (A53 230 mips, A73 480 mips @ 2314 MHz).
- The **per-frequency voltages** come from the bootloader FVMap: stock `exynos-acme.c` calls
  `cal_dfs_get_asv_table()` -> `fvmap_get_voltage_table()`, and `fvmap_init(dvfs_base_addr + fvmap_offset)` where
  `dvfs_base_addr = ACPM SRAM + (DVFS plugin base_addr & ~1)`. For this phone: **SRAM 0x2039000 + 0xc400 + 0x6000 =
  0x12400 (`base=0x12400` in the log)**. Layout: a 24-byte header per domain (`num_of_lv`, `o_ratevolt`) followed by
  `{u32 rate_khz; u32 volt_uv}` arrays (`cal-if/fvmap.h`).
- Recovered with a **read-only** dump at ACPM probe (`m142o`, TEST ONLY, commit in `src/m14/cpufreq-kernel` branch
  `a50-m14-fvmap`): `reference/m14-dvfs/fvmap-dump.txt` (150 log lines), decoded by `tools/m14/fvmap_decode.py` into
  `reference/m14-dvfs/m14-cpu-opp-energy.txt`. Run the decoder with `--dts` to
  reproduce `m14-cpu-opp-energy.dtsi`. The emitted `opp-hz` values are 64-bit
  Hz, and the stock cpufreq listing selects the 28 supported CPU rates.
  (That boot dumped the tables and then faulted on a *garbage* domain entry - idx 29 has an odd `o_ratevolt` and an
  unaligned `readl` oopsed; the dump code now skips unaligned/unused entries. No shipping code is affected.)

## Domains found
| FVMap idx | levels | range (kHz) | domain |
|---|---|---|---|
| 2 | 16 | 403000 .. 2054000 | **CPUCL0 (A53)**; phone limit 1742 MHz |
| 3 | 20 | 728000 .. 2704000 | **CPUCL1 (A73)**; phone limit 2314 MHz |
| 0,1,4-9,14,18,28 | — | — | MIF/INT/G3D/INTCAM/CAM/DISP/AUD/CP and later tables (not used here) |

## Tables (enabled levels, from the FVMap of this device)
See `m14-cpu-opp-energy.txt` for the full listing. Highlights:

| cluster | level | volt (µV) | capacity | power (EMS) | µW |
|---|---|---|---|---|---|
| A53 | 403 MHz | 600000 | 91 | 65.3 | 65 286 |
| A53 | 1053 MHz | 793750 | 223 | 298.5 | 298 544 |
| A53 | 1742 MHz | 1093750 | 369 | 937.8 | 937 771 |
| A73 | 936 MHz | 687500 | 414 | 384.9 | 384 893 |
| A73 | 1456 MHz | 812500 | 644 | 836.2 | 836 233 |
| A73 | 2080 MHz | 1087500 | 920 | 2140.1 | 2 140 135 |
| A73 | 2314 MHz | 1225000 | 1024 | 3021.0 | 3 021 028 |

## Unit verification
- FVMap rates are in kHz. The DT requires Hz. The original generated fragment
  omitted this conversion, which produced the m142p–m143c CPU clock regression.
  The two A73 FVMap rates below stock's 936 MHz floor are excluded from the
  corrected fragment.
- `coefficient * f * v² / 1e9` with f in MHz and v in mV yields numbers in the **milliwatt** range: A53 at 1742 MHz and
  1.094 V -> 0.94 W/core, A73 at 2314 MHz and 1.225 V -> 3.0 W/core. A four-core A73 cluster at max is therefore
  ~12 W dynamic; A53 cluster at max ~3.8 W. These are plausible dynamic powers for a 10 nm-class SoC and consistent with
  the stock EMS using them for relative energy comparisons.
- **The model has no static/leakage term.** For `opp-microwatt` we use `power * 1000` (µW), i.e. dynamic power only;
  the absolute scale is therefore a lower bound. IPA's `sustainable-power` must be set consistently (see below).
- **Capacity**: with the stock cross-domain convention the A53 tops out at 369/1024 and the A73 at 1024/1024, which is
  what Android/Samsung report; the `capacity-mips` 230/480 from the DT only enters through that ratio.
- **Cross-check against the ECT ASV matrix** (`stock-ect-dvfs-tables.txt`, 16 groups x levels): the FVMap voltages are
  2-16 % *above* the ECT group-0 row, consistent with the programmed values carrying the DVFS margin/SSA additions that
  `fvmap_copy_from_sram()` applies (`check_percent_margin`, `init_margin_table`). The FVMap is what stock actually feeds
  to `dev_pm_opp_add()`/ACPM, so it is the authoritative per-device table; the ECT matrix is the pre-margin raw data.

## Next steps (M14.2)
1. **Validate the EM with the current cooling policy** (verified `step_wise` baseline, m142j): add the OPP
   `opp-microvolt`/`opp-microwatt` from the fragment, enable `ENERGY_MODEL`, keep `schedutil` and the existing trips; the
   boot must behave like m142j (same caps, same residency) with the EM registered (`/sys/kernel/debug/energy_model`).
2. **Then BIG on `power_allocator`** in a separate boot, keeping the separate 2080 MHz cap at 80 °C / release 76 °C as
   a guard, and compare stock vs 6.18 under the same slow ramp: peak temperature, cap transitions, sustained
   performance (the ~1 Hz BIG flap is the thing to fix).
3. Channel-5 MIF notification stays a separate test; LITTLE keeps its emulation evidence.
