# M12.2 — power source, firmware and consumer contract (stock baseline)

Ticket `tasks/M12.2-power-contract.md`. Evidence: this note, `reference/m12-power/stock-config-and-drivers.txt`,
`src/m12/m122-stock/stock.txt` (raw reads, private); extracted stock DT in `reference/stock-dt/`. Rule 1 applies
throughout: what is not measured is marked **unverified**.

## 1. Stock software inventory (4.14, `src/samsung-a50-4.14-aa17rf2`)

| Layer | Stock pieces |
|---|---|
| MFD | `CONFIG_MFD_SM5713=y` — `drivers/mfd/sm5713_core.c`, `sm5713-irq.c`; DT `sm5713@49` (`siliconmitus,sm5713mfd`, IRQ on `gpa2`) in `reference/stock-dt/dtbo.0.dts:3208` |
| Charger | `CONFIG_CHARGER_SM5713=y` — `drivers/battery_v2/sm5713_charger.c`, `sm5713_charger_oper.c`; registers **two** power supplies (`sm5713-charger` and `otg`) |
| Fuel gauge | `CONFIG_FUELGAUGE_SM5713=y` — `drivers/battery_v2/sm5713_fuelgauge.c`; power supply name `sm5713-fuelgauge`; DT `sm5713-fuelgauge` + `battery_params` tables (fragment@battery) |
| Battery model | `CONFIG_BATTERY_SAMSUNG_V2=y` — `drivers/battery_v2/sec_battery.c`, `_data.c`, `_dt.c`, `_sysfs.c`; presents the `battery` power supply |
| USB-C / PD | `CONFIG_TYPEC=y`, `CONFIG_MUIC_SM5713=y`, `CONFIG_CCIC_SM5713=y` — `drivers/muic/{muic-core,muic_notifier,sm5713-muic,sm5713-muic-afc,sm5713-muic-ccic}.c`; DT `usbpd-5713@33` (`sm5713-usbpd,i2c`, IRQ on `gpa2`, VBUS discharge on `gpg0`) at `dtbo.0.dts:3185` |
| System PM | `CONFIG_SUSPEND=y`, `PM_SLEEP_SMP`, `SUSPEND_SKIP_SYNC`; `EXYNOS_PMU`, `EXYNOS_PM_DOMAINS`; DT `exynos-pm`, `exynos-powermode` (`reference/stock-dt/dt.dtb.0.dts`) |
| DVFS | `CONFIG_ACPM_DVFS=y` (ACPM channel 5), `exynos_cpufreq` with `energy_adaptive`; `exynos-devfreq` domains mif/int/intcam/disp/cam/aud with `simple_interactive` |

6.18 today: `power_supply` class, `typec`, `usb_role_switch`, `devfreq`, `cpufreq`, PSCI `SYSTEM_SUSPEND` are all
available; **none of the sm5713/sec-battery/muic/ccic drivers exist** in `drivers/mfd`, `drivers/power/supply` or
`drivers/usb/typec` in the 6.18 tree.

## 2. Consumer ABI (what userspace reads)

- **Standard properties** present on stock (`/sys/class/power_supply/{battery,ac,usb,otg,ps,sm5713-charger,sm5713-fuelgauge}`):
  `type online present status capacity capacity_level health technology voltage_now voltage_max voltage_min current_now
  current_max charge_now charge_full charge_counter charge_full_design energy_now energy_full temp temp_ambient
  power_now time_to_full_now manufacturer model_name serial_number scope`.
  Measured set (wall charger, full): `ac online=1 voltage_max=5 V current_max=3 A`; `battery status=Full capacity=100
  voltage_now=4316000 current_now=0 charge_full=4000000 charge_counter=3746000 temp=349 temp_ambient=349 technology=Li-ion
  health=Good`; `usb online=0`; `otg online=0`; `ps` (POWER_SHARING) `online=0`.
- **Samsung-specific battery attributes** (a wide, vendor-only set that the vendor health HAL and repowerd may read):
  `batt_*` (capacity/current/voltage/temp, `batt_chip_id`, `batt_type`, `batt_slate_mode`, `batt_misc_event`, …),
  `charge_type`, `charging_enabled`, `siop_level/siop_event/siop_activated`, `cisd_*` (cable/water detection),
  `direct_charging_status`, `wc_*` (wireless charging, unused on the A50 hardware?), `batt_temp_table`,
  `battery_cycle`, `charge_counter_shadow`, `error_cause`, `safety_timer_*`, `hv_charger_*`, `slave_chg_*`.
  Full name list in `src/m12/m122-stock/stock.txt` (private raw copy).
- **Other Samsung classes**: `/sys/class/sec/ccic`, `charger_notifier`, `hall_ic`, `exynos_tmu`; `typec port0` with
  standard typec attributes (`data_role`, `power_role`, `port_type`, `power_operation_mode`, `usb_power_delivery_revision`)
  and `port0-partner`.
- **Android side (vendor health HAL)**: `init.svc.health-hal-2-1-samsung` and `init.svc.healthd` run; `dumpsys battery`
  is unavailable in this container (`Can't find service: battery`) → the HAL's property reads must be taken from its
  source/binary or from `power_supply` reads under `lxc-attach`. **Unverified** which properties the HAL uses.
- **UT side**: which of the above upower/repowerd/usb-moded actually read is **not yet recorded** (needs a check of the
  UT packages and/or an inotify/strace style observation; `docs/03-kernel-contract.md` lists the intended set).

## 3. Stock baseline measured read-only (2026-12-01, owner present)

State: **wall charger connected, battery Full**, uptime 6.5 min, no suspend yet in this boot.

| Item | Value |
|---|---|
| AC | online, 5 V / 3 A max, temp 36.9 °C |
| Battery | Full, 100 %, 4.316 V, 0 mA, 34.9 °C, charge_full 4.0 Ah, counter 3.746 Ah, Li-ion, Good |
| USB / OTG / PS | usb offline, otg offline, power-sharing offline |
| Type-C | `port0`: power_role `source [sink]`, data_role `host [device]`, no partner device |
| Suspend | `/sys/power/state = freeze mem`, `autosleep` empty, `suspend_stats` all 0 (nothing suspended yet) |
| Wakeup sources | `gpio_keys` (0 events), `muic_wake` (3), `sm5713-charger` (1), `charger-aicl` (0), `rtc-s2mp` (0) |
| cpufreq | `exynos_cpufreq`, governor `energy_adaptive`; LITTLE max 1.742 GHz (13 steps from 403 MHz), big max 2.314 GHz; current 0.936–1.742 GHz |
| devfreq | mif 2.093 GHz, int 100 MHz, intcam 650 MHz, disp 167 MHz, cam 640 MHz, aud 394 MHz; governor `simple_interactive` |
| Thermal | BIG 43 °C, LITTLE 42 °C, G3D 43 °C, ISP 42 °C, ac 36.9 °C, battery 34.9 °C |
| Clocks | stock has **no** `/sys/kernel/debug/clk` → clock state must come from our 6.18 register reads (M8.1 R1/T3, M10.3 B2C) and ADR-0007/0010 evidence |
| DT (live) | `/proc/device-tree` is present but the sm5713/usbpd/battery/sec-battery/exynos-pm nodes were **not found** by name at depth ≤ 6 (stock flattens overlays differently) — the authoritative node text is the extracted `reference/stock-dt/dtbo.0.dts` |

**Still to measure (owner, cable changes):** on battery (idle, screen on and off), laptop USB-C (the PD-as-charger
defect, UD7 in `docs/02-baseline.md`), and a fixed idle window for `suspend_stats` + wakeup counters; power-key and
hall wake. Current state is the wall-charger one only.

## 4. Port boundary proposal (modern-first)

1. **Power supply representation**: mainline `power_supply` for battery/AC/USB/OTG with a small Samsung compatibility
   layer only for the vendor attributes the health HAL/repowerd demonstrably read (to be measured before deciding).
2. **Charger/fuel gauge**: port the sm5713 register access as an MFD + charger + fuel-gauge driver pair, but expose
   standard properties; **never write charge limits** (read-only first, then an owner-approved write path using the
   stock DT/battery tables only).
3. **USB-C**: standard `typec` + `usb_role_switch` on top of the sm5713 CCIC logic; the MUIC event notifier stays a
   Samsung-internal detail unless a consumer needs it.
4. **Suspend**: PSCI `SYSTEM_SUSPEND` with our existing wakeup infrastructure; the exynos-pm/powermode registers and
   wakeup masks must be recorded from the stock DT/source before the first suspend test (M12.7).
5. **Clocks**: CMU_PERI/CMU_CMGP validated automatic mode replaces ADR-0007/0010 (M12.3, new ADR).
6. **DVFS**: ACPM DVFS tables from the firmware; exynos-devfreq domains; M12.8 may close on "no safe path" by owner
   decision (not a DoD line).

## 5. Boot-test order

1. **M12.2** finish the stock baseline (cable states + idle suspend window) — no flashing, phone on stock.
2. **M12.3** CMU_PERI/CMU_CMGP real clocks (test boots; replaces ADR-0007/0010).
3. **M12.4** battery/charger/fuel gauge read-only on 6.18 (power_supply only, no writes).
4. **M12.5** USB-C role detection and the forced usb-moded mode removal (needs the role switch before S5).
5. **M12.6** blanking power (repowerd unmasked, touch power, hall).
6. **M12.1** must be closed before **M12.7** (suspend must not hit an uncontained ABOX storm).
7. **M12.8** DVFS, **M12.9** integration and DoD.

## 6. Open questions / unverified

- Which Samsung-only battery attributes does the vendor health HAL read, and which does UT/repowerd read? (measure)
- Does the A50 use the wireless-charging (`wc_*`) and C I S D paths at all? (hardware capability)
- The exact I2C bus/clock for `sm5713@49` and `usbpd-5713@33` in our DT (stock DTBO says which bus; must be mapped to
  the 6.18 i2c controllers, ADR-0007/0010 clock dependencies).
- Whether a mainline `sbs`/`max17xxx`-style fuel-gauge driver fits the sm5713 register map, or a vendor port is needed.
