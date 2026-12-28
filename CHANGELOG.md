# Changelog

What changed for the phone, newest first. Details and measurements: [log/](log/). What remains: [docs/14-remaining-work.md](docs/14-remaining-work.md).

Versions: `v<Linux version>-a50-<beta or rc number>`. Every version ran on our phone before it was published. All are pre-releases until deep sleep is settled and the final tests (M18) are done.

## Next version

- The hardware watchdog is on: a hung phone restarts by itself after at most one minute.
- After a kernel crash the phone restarts by itself instead of waiting in Download mode. The crash log is kept for reading.

## v6.18.70-a50-beta1 - 2026-12-29 (image `sac`)

First published version. Linux 6.18.70 (`android17-6.18-lts`) with 332 patches for the SM-A505F.

**Works:** screen with GPU, touch, keys, Wi-Fi (2.4 and 5 GHz, WPA2 and WPA3), Bluetooth music, sound, wired headset, LTE, calls, SMS, charging, memory card, USB mouse, keyboard and drive, rotation, automatic brightness, photo, video recording, flash, hardware video codec, restart and power-off.

**Newest changes, since image `rzp` of 2026-12-28**
- Video recording in the Camera app: a complete file with sound; before, the file was empty.
- Samsung's video decoders work: H.264, HEVC, VP8, VP9 and MPEG-4, up to 4K.
- The video chip asks for the memory speed it needs: 4K decoding at 47 to 58 instead of 27 to 34 pictures per second.
- Wi-Fi joins WPA3 networks.
- Fixed in the Linux video driver: a lost end-of-frame signal that could cost two seconds when jumping in a video.

**Known problems**
- Deep sleep does not wake up, so it is switched off. The battery drains faster with the screen off ([KI-01](docs/13-known-issues.md)).
- No GPS position yet.
- The hardware watchdog is off: a hung phone does not restart by itself.
- The Media Player of Ubuntu Touch decodes on the processor, so 4K videos are choppy there. This needs a change in Ubuntu Touch.
- Not tested: headset buttons, Bluetooth headset in a call, sound and photo in Waydroid, exFAT cards.

**Build it:** [reproduce/current/README.md](reproduce/current/README.md). There is no finished `boot.img`: it would contain Samsung firmware files whose terms for redistribution are not clarified, and the device-tree images are based on Samsung's own.
