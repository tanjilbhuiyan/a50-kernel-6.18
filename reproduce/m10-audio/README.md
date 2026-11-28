# Build the experimental audio stack (M10.4)

This profile adds the clean M10 audio series to the stable 70-patch M9 stack:
- the ABOX DSP;
- the RT5665 codec;
- the TFA9872 speaker amplifier, with a playback gate on the stored factory calibration;
- the A50 sound card.

It boots the **I6 runtime**, where PulseAudio uses the Android audio HAL (`module-droid-discover`). The ADR-0005 overlay
is gone (ADR-0005 is retired).

From a new clone, with the [same host prerequisites as the stable build](../m8/README.md):

```sh
python3 -I tools/reproduce_m10_audio.py --jobs 16
```

No private kernel worktree, backup, `ubuntu.img` or phone is needed. It uses the stable public builder with this
profile's 99-patch/config/runtime lock. The build:
- replays the patches and verifies the clean tree (`kernel_tree` in `sources.lock.json`);
- resolves the config without drift and runs the storage guard/sense tests;
- builds Image, raw DTB and BOOT, and checks the DTB, the I6 cpio and the I6 init against locked hashes.

It never flashes. Outputs land under `src/reproduce-m10-audio/`. `--work`, `--cache`, `--assets` and `--prepare-only`
mean the same as in the stable builder.

## Source
- The 22 clean patches after the A1 profile are in [m104-clean-patches](../../reference/m10-audio/m104-clean-patches/):
  - ABOX DMA/interfaces/card, the RT5665 codec and its TDM-slot fix, audio divider rounding;
  - the TFA9872 import, port, DSP transport and calibration gate, and the CMGP HSI2C variant;
  - the DT `tfadsp.bin` node (NXP speaker-protection library for the ABOX firmware);
  - `CONFIG_HIGH_RES_TIMERS` and `CONFIG_COMPAT_32BIT_TIME`. The 32-bit Android services need the latter: without it
    `clock_gettime` returns ENOSYS and the audio HAL crash-loops.
- The config is the A1 profile config plus exactly the audio symbols and what Kconfig derives from them.
- The I6 runtime is I5 without the ADR-0005 hook ([i6-init-delta.patch](../../reference/m10-audio/i6-init-delta.patch)).

## Evidence
Phone tests: [M10.3](../../log/2026-11-22-M10.3-tfa9872.md) and [M10.4](../../log/2026-11-26-M10.4-audio-integration.md).
- Earpiece and loudspeaker were audible to the owner.
- The headset and microphone paths were recorded against stock.
- With the I6 runtime (C6), PulseAudio ran on the HAL from boot, multi-user reached `running` with no failed units, and
  the owner heard a `paplay` tone. `parecord` captured ambient sound.

The locked DTB, cpio and I6 init equal the phone-tested C6 build. That test branch carries the same audio sources (the
clean DT adds only an ADR-0010 comment) plus diagnostic boot code. **This exact clean Image has not been flashed.**

## Limits
- Bluetooth A2DP was not re-tested with this runtime.
- No headset playback test (no headset available, jack detection not ported).
- The camera provider still crashes in Samsung's camera library (M13).
- ADR-0006 and ADR-0010 stay in force; CPU/AUD DVFS is not available.

A raw DTB is not a partition image. Any device test still requires the owner, compatible Ubuntu Touch/vendor contents
and verified stock rollback.
