# M15.1 — Stock (4.14.194 UT) parity audit, read-only, 2026-12-14

Method: `tools/m15/stock_audit.sh 192.168.1.152 ...` over the home Wi-Fi (no flashing, no writes on the phone).
Raw output `stock-audit-2026-12-14.txt` (IPs/MACs/SSIDs masked). Every measurement below is the reference the 6.18 side
must match in M15.2–M15.6.

| Row | Stock observation | What remains / owner |
|---|---|---|
| **G14 microSD** (`dwmmc2@13550000`) | Platform device `13550000.dwmmc2` exists; `mmc0` host registered; **no card**: no `mmc0:*` child, no `/dev/block/mmcblk*` | insert a card and repeat (insert/mount/throughput) |
| **G15 headset** | `switch` class exposes `h2w` (state 0, nothing plugged); `sec/switch/adc=0x1f`, `attached_dev=USB`; input device "Exynos9610-Audio Headset Jack"; audio HALs `audio.primary.exynos9610.so`, `audio@2.0/5.0` present | plug a headset: jack detect, routing, mic, media button |
| **G16 flashlight** | No LED class devices at all (`/sys/class/leds` empty); torch is the **camera flash** node `/sys/class/camera/flash/rear_flash` (0), platform `fimc-is-flash-gpio@0` | toggle stock torch (UT indicator if it exists) and measure the draw |
| **G17 NFC** | i2c `8-0027` with name `sec-nfc` bound | no Ubuntu Touch consumer exists → likely disposition; confirm on 6.18 the device binds |
| **P4 hall** | input devices `hall` and `certify_hall` registered next to `gpio_keys` | magnet/cover transition and the repowerd blank |
| **P5 VoLTE / HFP** | only `ril.volte.911call` present; **no IMS/VoLTE properties** -> VoLTE is not usable on this UT image | HFP needs a headset; VoLTE disposition |
| **P3 Wi-Fi throughput/latency** | 2.4 GHz only: 2422 MHz, signal -59..-63 dBm, **rx 6.0 / tx 11.0 Mbit/s MCS0-1**; host->phone ping **min/avg/max = 37.8 / 78.6 / 136.6 ms**; TCP over SSH host->phone 50 MiB in 74.4 s (**5.6 Mbit/s**), phone->host in 96.6 s (**4.3 Mbit/s**) | 6.18 currently: ~9 Mbit/s and avg 124 ms -> throughput already better, **latency worse** (power save suspected) |
| **P3 profiles** | stock uses `wlan0` here (Halium UT), the `swlan0` names come from the stock Android profile store | decide the migration shape in M15.2 |

Note: Android's `ping` from the shell fails with `socket: Permission denied` (SELinux), so latency is measured host->phone,
which is the same radio path. 5 GHz association does not work even on stock UT (known M9 finding) - M15.2 must record that
as a stock-side limitation rather than a 6.18 regression.
