# ADR-0005 — Defer the Android audio HAL in PulseAudio with a per-boot read-only overlay

Status: **Retired** (2026-11-29, end condition met in M10.4 C6; accepted 2026-11-18, owner: "yes, approve option A")

## Context
On 6.18 the Android audio HAL (`init.svc.vendor.audio-hal`) crash-loops, because the ABOX/TFA9872 audio drivers are
not ported (M10). M7.5 I1 (`log/2026-11-17-M7.5-integration.md`, section "I1") traced the M7.5 session failure to it:
1. PulseAudio's startup script `/etc/pulse/touch.pa` loads `module-droid-discover`, which talks to that HAL over
   hwbinder. PulseAudio blocks in startup, never answers clients (`pactl info` times out), and its `Type=notify` unit
   never becomes ready.
2. `lomiri-telephony-service-handler` never takes its D-Bus name and is stopped after 90 s (the link to PulseAudio is
   strongly indicated, not proven).
3. Lomiri's synchronous calls to the handler time out, its READY comes too late, and systemd stops it after 120 s.
   This also fails `ubuntu-touch-session-unencrypted.target`.

On stock 4.14, PulseAudio is ready 5 s after start and Lomiri 4.9 s after start (same section). Swapping the sound
server would not help: any Halium sound server goes through the same HAL. The standing rule "no mixer or PulseAudio
state changes" applied; the owner approved this exception for M7.5.

## Decision
For every 6.18 boot until the audio drivers are ported (M10) or this ADR is replaced, a per-boot runtime hook:
1. Checks the sha256 of the rootfs `/etc/pulse/touch.pa` (stock `04046fa3fa4ff1247705034f42fe03457d57414cdb7a9336e74246419666ccd0`)
   and refuses to continue if it is different.
2. Bind-mounts, read-only and before the phablet user session starts, a copy of that file from `/run` that is
   identical except that the `module-droid-discover` block is removed. PulseAudio's own `module-always-sink` then
   provides a null (silent) sink.

The rootfs and vendor partition are not changed; the overlay disappears at reboot and is never used on 4.14. The
Android audio HAL, mixer settings, volumes and stored stream state are not touched, and no audio device is faked.

## Consequences
- PulseAudio can become ready without the HAL, which should let the telephony handler and Lomiri start (to be verified
  in M7.5 I2).
- There is no sound, microphone, call audio or audio routing on 6.18 while this is in place. Nothing may describe audio
  as working.
- M10's DoD gains: this overlay is removed and PulseAudio uses `module-droid-discover` with the ported drivers.
- Any other rootfs file overlay needs its own ADR.

## Update (2026-11-18, M7.5 I2)
I2 verified the decision's effect: PulseAudio is active at 35.8 s with the overlay. Context item 2 was wrong: the
telephony handler still times out with PulseAudio working, and it blocks before creating a D-Bus connection or a
PulseAudio client (log section "I2"). The decision stands for PulseAudio itself; the handler/Lomiri stall has another
cause, investigated separately.

## Retirement (2026-11-29, M10.4)
The decision's own end condition ("until the audio drivers are ported (M10)") is met:
- M10.3 ported ABOX, RT5665, TFA9872 and the machine driver (speaker audible, B2b5).
- M10.4 C3/C4 found and fixed why the 32-bit HAL crash-looped: `CONFIG_COMPAT_32BIT_TIME` was unset, so the compat
  `clock_gettime` syscall returned ENOSYS.
- C5 played sound through PulseAudio with the overlay unmounted at runtime. C6 booted the I6 runtime
  (`tools/m10/make_i6_runtime.py`: I5 without this hook):
  - multi-user `running` with 0 failed units, PulseAudio on `module-droid-discover` from boot with the stock sinks;
  - speaker heard by the owner, and the microphone recorded through `source.primary-in`.
- Evidence: `log/2026-11-26-M10.4-audio-integration.md`, `reference/m10-audio/m104c5-*`, `m104c6-*`.

The overlay files stay in `tools/m75/` as history; no 6.18 runtime built from I6 on contains the hook.
