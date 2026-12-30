# T10 — Release kernel without test code
Status: done 2026-12-31 · Group: A (Small fixes, then beta 2) · Size: M · Needs: laptop, one flash · From: docs/12 part 2

## Goal
The release kernel runs no test code that costs battery or storage.

## Steps
1. List what `CONFIG_A50_DIAG`, `CONFIG_FB_A50_DIAGNOSTICS` and the log follower still do.
2. Keep the restart after a crash and the crash log. Switch off what costs battery or storage, limit the size of the log. No other clean-up.

## Done when
- [x] All normal checks pass.
- [x] A test crash still restarts the phone and leaves a readable log.

## Result, 2026-12-31
Image `saq` (kernel e10b1530b, BOOT ecfd5ea5fb976197), only settings and the start script changed:
- Both observers of the bring-up are gone. One wrote states into the kernel log up to 340 s after the start, the other copied the kernel log to `/run` without a limit (345 MB once).
- No `loglevel=7 ignore_loglevel`, and systemd logs to its journal only, not a second time to the kernel log. The bootloader itself passes `loglevel=4 printk.devkmsg=on`.
- `CONFIG_FB_A50_DIAGNOSTICS` off: no register dumps of the display 2 s and 405 s after the start.
- `CONFIG_A50_DIAG` stays: it writes the crash log and restarts the phone. Without a crash it only paints and marks four stages during the start.

0 faults, all parts as on `sap`, systemd "running" without a failed unit. The two failed camera pictures are the dark room (mean brightness 1 of 255).
Crash on purpose after 110 s: back on USB after 39 s, `tools/m18/crashlog.py` shows the whole log up to the panic.
