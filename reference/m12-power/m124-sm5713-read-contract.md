# M12.4 — SM5713 read-only contract (from the stock 4.14 sources)

Sources: `src/samsung-a50-4.14-aa17rf2/drivers/battery_v2/{sm5713_fuelgauge.c,sm5713_charger.c}`,
`include/linux/mfd/sm5713-private.h`, stock DTBO (`reference/stock-dt/dtbo.0.dts`, `sm5713@49`,
`usbpd-5713@33`, `fragment@battery`). Bus from M12.2: **i2c_1 (`0x13840000`, 378 kHz, PERI gate)**.

## One I2C bus, three slave addresses

| Address (`>>1`) | Block | Stock nodes |
|---|---|---|
| `0x92>>1 = 0x49` | charger + MFD | `sm5713@49` (`siliconmitus,sm5713mfd`), IRQ `gpa2` index 2, `sm5713,wakeup` |
| `0x4A>>1 = 0x25` | MUIC | (child) cable/device type, VBUS voltage |
| `0xE2>>1 = 0x71` | fuel gauge | `sm5713-fuelgauge` (child), battery tables in `fragment@battery` |

## Fuel gauge registers (read-only) and the stock conversion

| Reg | Name | Conversion (stock code) |
|---|---|---|
| `0x00` | DEVICE_ID | chip/version |
| `0x04` | STATUS | FG status bits |
| `0x05` | SOC | word: `% = (((raw & 0x7f00) >> 8) * 10 + ((raw & 0x00ff) * 10) / 256) / 10` |
| `0x06` | OCV | open-circuit voltage |
| `0x07` | VOLTAGE_VBAT | word, mV (VSYS fallback when `AUX_STAT` bit 1/… is set) |
| `0x08` | CURRENT | `((raw & 0x3fff) * 1000) >> 11` mA, sign bit `0x8000` |
| `0x09` | TEMPERATURE | `((raw & 0x7ff0) * 10) >> 8` in 0.1 °C, sign bit `0x8000` |
| `0x0A` | SOC_CYCLE | `raw & 0x3ff` (cycle count) |
| `0x0B` | VOLTAGE_VSYS | word, mV |
| `0x10` | OP_STATUS | init/operating flags (read-only probe check) |

## Charger registers (read-only subset)

`0x00` INT_SOURCE, `0x0D..0x12` STATUS1..STATUS6 (charging state, cable/input, fault), `0x15` VBUSCNTL (read the
bootloader value only). **Never write** CNTL*/CHGCNTL*/VBUSCNTL in M12.4 — the stock 4.14 charger state machine (and the
bootloader before it) owns them; write paths are a later, owner-approved step with stock values only.

## MUIC registers (read-only subset)

`0x00` DEVICE_ID, `0x07/0x08` DEVICETYPE1/2 (cable/charger type), `0x0C/0x0D` VBUS_VOLTAGE1/2. These give `usb`
`online`/type for the `power_supply` view (and feed M12.5's UD7 work).

## Battery data (DT, carried over unchanged)

`fragment@battery` → `sm5713-fuelgauge` properties: `fuelgauge,capacity_max/min/margin`, `sw_v_empty_*`,
`cv_data`, and the `battery_params` tables (`battery0,battery_table0/1/2`, `rce_value`, `rs_value`, `temp_cal`,
`ext_temp_cal`, …). These are **taken from the stock DTBO verbatim**; nothing is invented. Read-only first means the
capacity can be the FG's SOC and the temperature the FG's, with the tables used only where a stock formula needs them
(the full `sec_battery` state machine and its compensation are **not** reimplemented unless a consumer needs it).

## Stock read-only baseline (2026-12-03, home, wall charger, `reference/m12-power/m124-stock-fg.txt`)

Stock 4.14.194, i2c-1 (`13840000.i2c`) carries `1-0025` (MUIC), `1-0049` (charger/MFD) and `1-0071` (FG) — exactly the
contract above. `/sys/class/power_supply/battery` at that moment: `capacity=90`, `voltage_now=4354000`,
`current_now=866`, `temp=303` (30.3 °C), `status=Charging`, `charge_type=Fast`, `batt_current_ua_now=854000`,
`batt_current_ua_avg=866000`, `batt_temp=303`, `batt_vol_adc=0`.

**Unit quirk to reproduce carefully:** stock's generic `current_now` reads **866** while its own Samsung attribute
`batt_current_ua_now` reads **854000** — i.e. the vendor driver fills the generic property with **mA** even though the
`power_supply` convention is µA (upower therefore shows ~0.87 mA on stock). A standard 6.18 driver should report
**µA** (`854000`), which is the correct value; M12.4's acceptance compares ranges, so the difference is expected and
should be noted in the test, not "fixed" by copying the quirk.

The Samsung-only attributes (`fg_capacity` prints register values, `fg_cycle=0`, `fg_fullcapnom=4`,
`fg_full_voltage="4350 4280"`, `battery_cycle=-1`) come from the vendor state machine; the read-only 6.18 driver does
not need them.

## Proposed 6.18 shape (read-only first)

1. `drivers/mfd/sm5713.c` — i2c client at `0x49`, regmap (8-bit reg, 16-bit values), IRQ domain on the DT GPIO,
   instantiates two children on the same adapter: FG (`0x71`) and MUIC (`0x25`).
2. `drivers/power/supply/sm5713_fuelgauge.c` — `power_supply_desc` named `battery`: `capacity` (FG SOC), `voltage_now`
   (VBAT), `current_now`, `temp`, `status` (from the charger state), `technology`; `get_property` only.
3. `drivers/power/supply/sm5713_charger.c` — read-only `usb`/`ac` supplies from STATUS1../MUIC DEVICETYPE + VBUS.
4. DT: the stock `sm5713@49` node + `fragment@battery` data carried into the A50 DTS; `status = "okay"` only after the
   read-only probe works.
5. No `power_supply` write path, no charger register writes, no battery-table rewriting.

## Test plan (needs the phone on stock first)

- Boot 6.18 with the driver: `battery`/`usb`/`ac` present; capacity/voltage/temp/status within the M12.2 stock ranges on
  the same charger state; upower reports % and state; wall-charger plug/unplug flips `status`/`online` within seconds;
  no charger-register writes (verify the STATUS/CNTL values unchanged before/after); 900 s dump clean; stock restored.

**Status 2026-12-01: contract recorded (host-only). The phone was not reachable from the host on the home network
(only the router and one dropbear device answered a /24 sweep), so the boot test is pending the owner.**
