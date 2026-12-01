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
  is unavailable in this container (`Can't find service: battery`). Measured 2026-12-01 from the stock binaries
  (read-only copies as `phablet`, kept outside the repo; `strings`):
  - `/vendor/bin/hw/android.hardware.health@2.1-service-samsung` and `/vendor/lib64/hw/android.hardware.health@2.0-impl-2.1-samsung.so`:
    **64-bit** (aarch64, Android 30). Paths are built at run time from `/sys/class/power_supply/<name>/<attr>`; the
    lookup table (from its "…Path not found" messages) is: standard `capacity`, `capacity_level`, `status`, `health`,
    `present`, `online`, `technology`, `temp`, `voltage_now`, `current_now`, `current_avg`, `cycle_count`,
    `charge_full`, `charge_full_design` (µAh), `charge_type`, `time_to_full_now`; Samsung `batt_type`, `capacity_max`,
    `hv_charger_status`-style high-voltage charger, power sharing (`ps`), `sec_event`/current event, the `cisd_*`
    set (`cisd_data`, `cisd_wire_count`, cable/event/pd/power/tx/wc data) and `wc_param_info`. Supply types it
    understands: `Battery`, `Mains`, `USB`, `USB_PD`, `Wireless`. A missing attribute only logs "… not found"
    (non-fatal).
  - **It reads and writes EFS files**: `/efs/Battery/batt_capacity_max` (read at start, written back), and creates/
    writes `/efs/FactoryApp/{prev_batt_data, batt_cable_count, batt_temp_charge, rtc_status, cisd_data,
    cisd_cable_data, cisd_event_data, cisd_pd_data, cisd_power_data, cisd_tx_data, cisd_wc_data}`; it also writes the
    sysfs attributes back (`fileWriteString`, e.g. `cisd_wire_count`, capacity max). Also `/sys/class/sec/rtc/rtc_status`,
    `/sys/power/rtc_status`.
  - **On 6.18 today** (`reference/m12-power/m12r1-dump.txt` ~29.5 s): `healthd` and `health-hal-2-1-samsung` start,
    log `No battery devices found`, `battery none chg=`, and fail to open `/efs/FactoryApp/batt_cable_count` and
    `/efs/FactoryApp/batt_temp_charge` (ENOENT): the real EFS is never mounted writable (rule 5; ADR-0011/0012 copy only
    the modem files into a tmpfs). Where the container's `/efs` resolves on 6.18 is **unverified** (no `/efs` in the
    container rootfs tree as seen from the host).
- **UT side** (same method, `/usr/libexec/upowerd`, `/usr/sbin/repowerd`, `/usr/sbin/usb_moded`, all **64-bit**):
  - **upowerd** (Linux backend): `type`, `online`, `present`, `status`, `capacity`, `capacity_level`, `technology`,
    `temp`, `voltage_now`, `current_now`, `power_now`, `energy_now/full/full_design/avg`, `charge_now/full/full_design`,
    `charge_types`, `charge_control_start/end_threshold`, `cycle_count`, `usb_type`, `manufacturer`, `model_name`,
    `serial_number` (the last one must never be published). Standard properties only.
  - **repowerd**: no `power_supply` sysfs reads (power state comes over D-Bus from upower); suspend through libsuspend
    (`/sys/power/autosleep`, `earlysuspend` `wait_for_fb_sleep/wake`, `wake_lock`/`wake_unlock`, `wakeup_count`,
    `state`) or Android `ISystemSuspend`; `CLOCK_REALTIME_ALARM` timerfd for wake-ups (needs an RTC alarm wakeup);
    `/sys/class/leds/lcd-backlight` and `/sys/class/backlight` for blanking; listens to ofono `VoiceCall`.
  - **usb_moded**: udev `power_supply` events with `POWER_SUPPLY_ONLINE`, `TYPE`, `REAL_TYPE`, `PRESENT`, `STATUS`,
    `CAPACITY`, on **`/sys/class/power_supply/usb`**, plus `/sys/class/udc` and `/sys/power/wake_lock`. This explains
    the stock laptop defect (UD7): the PC cable sets `ac online=1` and `usb online=0`, so usb_moded sees no USB host.
    On 6.18 the `usb` supply must report `online=1` with an SDP/CDP type when a PC is attached.

## 3. Stock baseline (read-only, measured 2026-12-01, owner present)

Two stock sessions with `tools/m12/collect_m122_stock.sh` (read-only, no writes; raw copies under `src/m12/m122-stock/`):

| Item | Value |
|---|---|
| Wall charger, battery full (home, 02:xx) | ac online, 5 V / 3 A max; battery Full 100 %, 4.316 V, 0 mA, 34.9 °C |
| Wall charger, battery full (office, 12:44, 9 h 52 min uptime) | ac online, battery Full 100 %, **4.281 V**, 0 mA, **25.9 °C** |
| USB / OTG / PS | usb offline, otg offline, power-sharing offline (wall charger only) |
| Type-C | `port0`: `power_role = source [sink]`, `data_role = host [device]`, no partner |
| cpufreq | `exynos_cpufreq`, `energy_adaptive`; LITTLE max 1.742 GHz (13 steps), big max 2.314 GHz |
| devfreq | mif 2.093 GHz, int 100 MHz, intcam 650 MHz, disp 167 MHz, cam 640 MHz, aud 394 MHz (`simple_interactive`) |
| Thermal | BIG 43 °C, LITTLE 42 °C, G3D 43 °C, ISP 42 °C, ac 36.9/26.1 °C, battery 34.9/25.9 °C |
| Clocks | stock has **no** `/sys/kernel/debug/clk` → clock state from our 6.18 register reads (M8.1 R1/T3, M10.3 B2C) |

**Suspend and wakeup baseline (stock, 9 h 52 min uptime, wall charger, idle periods included):**
`/sys/kernel/debug/suspend_stats` → **success 1922, fail 83 = 4.1 % failure rate**; per step `failed_freeze` 20,
`failed_suspend` 44, `failed_suspend_late` 3, `failed_suspend_noirq` 1, no resume failures. Last failure:
`last_failed_dev = alarmtimer`, `last_failed_errno = -16 (EBUSY)`, step `suspend`/`freeze` — an active alarm/wakeup
aborted the suspend (expected pattern, not a hardware fault). This is the number **M12.7** compares against; the older
"~20 %" note refers to a different window/device state.
Wakeup-source counters (same boot): `rtc-s2mp` 112 wakeups / 112 events, `s2mpu09-rtc` 121 events / 113 wakeups,
`gpio_keys` 4 events, `muic_wake` 8 events / 1 wakeup, `wlbtd_wl` 12 events / 2 wakeups, `sm5713-charger` 1 event,
`charger-aicl` 0. The RTCs dominate idle wakeups; charger/MUIC produce the cable events.

### Cable states measured (2026-12-01, `tools/m12/watch_m122_cable.sh` on the phone, 5 s change log)

| State | `ac` (online/Vmax/Imax) | `usb` | Battery | `charge_type` / `batt_charging_source` | Type-C port0 |
|---|---|---|---|---|---|
| Wall charger (5 V) | 1 / 5 V / 3 A | 0 | Full, 4.30 V, 0 mA | Fast / 19 | `source [sink]` / `host [device]` |
| Wall charger (PD) | 1 / **9 V / 1.666 A** | 0 | Charging -> Full, 4.36 V, +0.26 A | Fast / 19 | unchanged |
| **Unplugged** | **0** / 5 V / 475 mA | 0 | **Discharging**, 4.30 V | **N/A / 1** | unchanged |
| **Laptop USB-C** | **1 / 5 V / 3 A** | **0** | Charging, 4.27 V | Fast / 19 | `source [sink]` / `host [device]` |

The laptop is reported exactly like a 5 V charger: `ac online=1`, `usb online=0`, "Fast" charging, and the Type-C data
role never becomes `device`. That is the **UD7** defect signature to reproduce (and then fix in M12.5): usb-moded keys on
`/sys/class/power_supply/usb` (`POWER_SUPPLY_ONLINE`, `TYPE`, `REAL_TYPE`), which stays 0 on stock with a PC attached.
A real PD charger is distinguishable (`ac` 9 V / 1.666 A). `muic_wake` event counts (22->24->26->27->30) track each
cable change, so the MUIC notifier works even though the power-supply view is wrong.

**Still to measure (needs the owner, no flashing):** a controlled idle window (suspend_stats + wakeup counters
before/after; the 9 h 52 min counters above already give the baseline), power-key wake (gpio_keys is registered and has
4 events, but no explicit wake test yet) and hall wake (needs a magnet; hall transitions are M12.6 scope).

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

Decisions/ADRs needed during M12 (none may be taken without the owner):
- **ADR-0013** (**Accepted 2026-12-01**): ABOX DSP-stop containment (M12.1) — A + D + E, C as a best-effort
  dump only, B not taken.
- **New ADR superseding ADR-0007 and ADR-0010**: CMU_PERI/CMU_CMGP real clocks in a validated mode (M12.3).
- **Charger write path** (M12.4): only stock DT/battery values; owner approval, ADR if it goes beyond the bootloader state.
- **Health HAL EFS files** (M12.4): leave failing (today) or a read-only RAM copy of `/efs/Battery/batt_capacity_max`
  (would extend ADR-0011/0012 → new ADR). The `/efs/FactoryApp` writes stay failing or land in RAM only.
- **Suspend path** (M12.7): PSCI `SYSTEM_SUSPEND` vs the Exynos PM/flexpmu sequence — ADR if a firmware-call sequence
  is copied from the 4.14 source.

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
- ~~The exact I2C bus/clock for `sm5713@49` and `usbpd-5713@33`~~ **resolved 2026-12-01**: stock DTBO `__fixups__`
  (`dtbo.0.dts:4451`, `:4524`) map `fragment@42` (`sm5713@49`) to label `i2c_1` and `fragment@41` (`usbpd-5713@33`)
  to `i2c_0`; the base DT `__symbols__` (`dt.dtb.0.dts:6402-6403`) give `i2c_0 = /i2c@13830000`, `i2c_1 =
  /i2c@13840000` (`samsung,s3c2440-i2c`, SPI 247/248, clocks `0x22b`/`0x22c` = `GATE_I2C_0_QCH`/`GATE_I2C_1_QCH`,
  `CLK_PERI_BASE+5/+6` — CMU_PERI). Our 6.18 DT already enables both (`exynos9610-a50.dts` `&i2c_0`, `&i2c_1`, 400 kHz,
  `peri_bus_bootclk` 66.625 MHz fixed clock, ADR-0007) with no children yet. M12.4/M12.5 can start on the fixed
  clock; M12.3 moves them to `GATE_I2C_0/1_QCH`.
- Whether the health HAL should get `/efs/Battery/batt_capacity_max` (capacity scaling) on 6.18 — only as a read-only
  RAM copy, which would need a new ADR like ADR-0012; it must never reach the real EFS writable.
- Whether a mainline `sbs`/`max17xxx`-style fuel-gauge driver fits the sm5713 register map, or a vendor port is needed.
