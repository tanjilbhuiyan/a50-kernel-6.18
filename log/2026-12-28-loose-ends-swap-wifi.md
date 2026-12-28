# 2026-12-28: loose ends: swap, networks joined on the wrong Wi-Fi device (`rys`, `ryt`)

## Swap

- The first fix (no `max_comp_streams` in the zram line) was installed and **did not work**: Android 11's `fs_mgr` opens that file whenever it has to set
  the size. The container has no `/dev/block/zram0` either.
- Now Ubuntu Touch's `a50-container-prepare.sh` sets up the swap itself. Installed in the phone's system image with the owner's go; the old file is
  `/userdata/a50-container-prepare.sh.before-swap-fix`. After a restart: 2.8 GB zram swap, container and desktop normal, 0 faults.
- Published in our a50-ubuntu-touch branch `a50-618-daily`.

## "Right password, but the phone does not connect"

- Owner's report: an office guest network (WPA2, 2.4 and 5 GHz) refused, a Pixel connects.
- Cause: NetworkManager had saved and tried the network on **`p2p0`**. That device says it is a station, but the driver refuses to connect with it
  ("Association request to the driver failed", three rounds in the log). The password was right: the same saved network moved to `wlan0` connects at once,
  10 of 10 pings, and again by itself after two restarts.
- Not new: 2 other saved networks were pinned to `p2p0`, and 9 to `swlan0`, the second station of the 4.14 kernel, which 6.18 does not have. This can
  explain part of the older Wi-Fi trouble on both kernels; that is not proven.
- The other entries were left as they are: every network with a successful connection on 6.18 has its own `wlan0` entry.
- Kernel fix in `rys` (= `ryr` + this): `p2p0` is not registered unless `CONFIG_SCSC_WLAN_P2P_NETDEV` is set. Access point and Wi-Fi Direct group
  modes stay. Samsung's `CONFIG_SCSC_WLAN_STA_ONLY` was not used, because it also removes the hotspot.

- `rys` (c8ae6a21f, BOOT c4c4c625b61388db, DT a82369196921262b) flashed: all normal checks pass, 0 faults. `p2p0` is gone. A network saved without a
  device name goes to `wlan0`: connected, 5 of 5 pings.

## Hotspot, first test on 6.18 (`rys`)

- Works on channels 1, 6, 11 and 36; on channel 6 the laptop sees it at full signal. No device joined it yet.
- Fails on channels 12 and 13, 13 twice: the firmware answers "invalid parameters" (0x0026). NetworkManager picked channel 13 by itself when no channel was given.
- The driver's own rules forbid starting a network on 12 and 13 and mark 52-144 as radar channels, but the kernel's channel list shows neither mark. Open.
- Not compared with `ryr` or stock.

### Cause and fix (`ryt`)

- cfg80211 asks the old CRDA helper, which the phone does not have, waits 3 s and then returns all channels to their original marks. Proven on `rys`:
  18 marks, `iw reg set US`, 6 s later 0. The kernel repeats such a request at the start, which fits the marks being gone after a normal start.
- Fix: the driver owns its channel rules (`REGULATORY_WIPHY_SELF_MANAGED`), f00816f38. Our old work item for the locking problem of M9.3 is gone.
- `ryt` (BOOT 2a006ca64a1dcdf5, DT a82369196921262b): normal checks pass, 0 faults. 18 marks after the start and after a country request. Hotspot starts
  with no channel given, on 2.4 GHz and on 5 GHz; Wi-Fi reconnects afterwards. Test: `tools/m15/wifi_channel_rules.sh`. No device joined the hotspot yet.

## Memory card message at every start

Not a kernel fault. `ciborium` lists all storage when the desktop starts and reports the card as new. The kernel finds it once at 2.1 s. For the Ubuntu Touch list.

## Battery drain with the screen off, first look (`ryt`)

- 25 s with the screen off, charger connected: CPUs more than 99 % idle, camera, video and scaler blocks off. Software is not the main user.
- The memory clock never goes below 1014 MHz, because our table ends there. Stock goes to 419 MHz with the GPU at its lowest speed. INT, DISP and AUD stay
  at the bootloader's speed; stock's INT goes to 100 MHz.
- `ryu` = `ryt` + stock's low memory levels, used only with the panel off (bfcfd790b). Test in one unplugged session: `tools/m13/drain_phases.sh`.
- Open: stock also raises the memory speed with the CPU speed, and on request of the modem. Neither is connected; the modem has not asked so far.
- `ryu` (BOOT 40c43a251030604e, DT 76bf8531906f4ca8): memory at 419 MHz with the panel off, 1014 MHz with it on. Normal checks pass, but one of three camera
  shots reported a failed capture.
- **Not caused by the slow memory:** on `ryu` the front camera also failed 1 of 14 photos with the memory measured at 1014 MHz all the time. An older, rare
  fault. The commit text of 051ec0b40 suggests otherwise; this note is the correct one.
- Found on the way: the camera driver's memory requests were not connected to anything. Stock's table asks for 1352 MHz for the front preview and 1794 for the photo.
- `ryv` = `ryu` + those requests (051ec0b40, BOOT f60d0a25446172c8, DT ecd3818e2fd1ec05): normal checks pass, 0 faults. During a front photo with the panel
  off: 1352 MHz preview, 1794-2093 MHz photo, back to 419 MHz.
- Video codec, scaler and JPEG have no such request: with the panel off they run at 419 MHz, only slower.
- Mistake during the test: one read-only `dd` on the internal storage partition `sda32`, against our rule for raw access. It ended at once; nothing was written.
- 40 front photos in a row on `ryv`, panel off: 2 with a failed capture, also with the fast memory. So `ryv` does not cure the rare fault; loose end.

### Unplugged measurement on `ryv` (screen off, awake, Wi-Fi and modem on, 6 phases of 52 s, 13 samples each)

| Memory | mean of the three phases | lowest samples |
|---|---|---|
| 419 MHz | 159, 174, 168 -> 167 mA | 149 mA |
| 1014 MHz | 174, 174, 173 -> 174 mA | 152 mA |

- **The memory speed is not the main cause:** it saves about 7 mA. About 150 mA are drawn all the time.
- A73 cluster power-down: 47-54 successful and about 153 refused requests per second, powered down 40-48 % of the time. In the C3 test of 6 December it was
  74 % successful and 58 % of the time, and C3 was worth about 30 mA there.
- Wakeups: no single source. 138 scheduler ticks/s, 32 delayed-work timers/s, 27 remote wakeups/s from idle; `secure_storage`, `wlbtd` and keymaster restart loops.
- Next: Wi-Fi, modem, A73 cores and the restart loops switched off one at a time: `tools/m13/drain_parts.sh`.
