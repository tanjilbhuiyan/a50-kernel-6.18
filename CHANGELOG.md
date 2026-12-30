# Changelog

What changed for the phone, newest first. Details and measurements: [log/](log/). What remains: [docs/14-remaining-work.md](docs/14-remaining-work.md).

Versions: `v<Linux version>-a50-<beta or rc number>`. Every version ran on our phone before it was published. All are pre-releases until deep sleep is settled and the final tests (M18) are done.

## v6.18.70-a50-beta2 - 2026-12-31 (image `saq`)

Fixes and release settings. Linux 6.18.70 with 345 patches, 13 more than beta 1.

**Changes for the user**
- A hung phone restarts by itself after at most one minute: the hardware watchdog is on.
- After a kernel crash the phone restarts by itself instead of waiting in Download mode, except in the first minute after a start. The crash log is kept for reading.
- The two test programs of the development no longer run at every start. One of them copied the kernel log into memory without a limit.
- Less logging: normal log level, and system services log to the journal only.

**Fixed in the drivers**
- USB supply for accessories: if the chip refuses to switch it off, the driver keeps trying instead of believing that it is off. A failed switch between phone and accessory role is repeated.
- Camera flash: repeated requests cannot keep it on longer than 1.5 seconds.
- File copy over USB: a short read no longer loses the rest of a packet.
- GPS: the send queue uses one checked position.
- Sensors: the lengths of the packets from the sensor chip are checked.
- Power driver: a failed start leaves nothing behind.
- Storage, grip sensor and processor clock are prepared for deep sleep. Deep sleep itself stays off.
- Start scripts: a failed mount of the Android partitions is undone, and errors while copying the modem files are reported.

**Known problems**
- Deep sleep does not wake up while Wi-Fi or the modem is on, so it is switched off. The battery drains faster with the screen off ([KI-01](docs/13-known-issues.md)).
- No GPS position yet.
- The Media Player of Ubuntu Touch decodes on the processor, so 4K videos are choppy there. This needs a change in Ubuntu Touch.
- Not tested: headset buttons, Bluetooth headset in a call, sound and photo in Waydroid, exFAT cards, copying large files over USB, and since the changes above: a photo with flash, a USB mouse or keyboard (a USB drive was tested).

**Build it:** [reproduce/current/README.md](reproduce/current/README.md). There is no finished `boot.img`, for the reasons given under beta 1.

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
