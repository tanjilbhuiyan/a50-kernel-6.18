# 2026-12-29: first pre-release, repository check, hardware watchdog

The owner has removed the four skills that `CLAUDE.md` calls mandatory; they were not used in this session.

## Pre-release and pipeline (owner's go)

- `tools/check_repo.py`: locked inputs, private data, links, scripts; `--source` applies all patches to the base kernel and compares the tree.
  `.github/workflows/check.yml` runs it on every push (80 s), `release.yml` makes a pre-release from a version tag that we push by hand.
- First runs found: 7 links to truncated patch names, 19 links into `src/` (exist only on the laptop), 1 link to an uncommitted patch, one script with a syntax
  error. Fixed. The "serial number" in `reference/live-dt-compatibles.tsv` is the word REDACTED, a false alarm.
- **`v6.18.70-a50-beta1` published** (image `sac`): 332 patches, configuration, lock file, checksums. No `boot.img`, no device-tree images.
- The local `gh` tool belongs to another account of the owner and is not used.

## Watchdog (owner's go)

Stock: `watchdog_cl0@10050000`, PMU registers 0x404/0x408/0x40c bit 23, counter from the 26 MHz oscillator. That is the Exynos 7 variant of the mainline
driver; only a compatible and the device-tree node were needed (59d9ce7a0, ad33906ba). The second watchdog of stock only backs up the first one and stays out.
The kernel feeds it from its start (`s3c2410_wdt.tmr_atboot=1`), then systemd (`systemd.watchdog_sec=60`); 60 s because heavy load can hold systemd up.

**`sad`** = `sac` + watchdog, kernel ad33906ba, BOOT 77003972d5b9ba8c, DT d5af58e52c224e5e. Flash checks: chain rc 0, 0 faults, 41 camera nodes; photo fails in
the dark as usual.

| Test on `sad` | Result |
|---|---|
| Counter speed | 11861 counts in 10.86 s = 1092/s, 65525 counts = 60.0 s |
| systemd | "Using hardware watchdog 'S3C2410 Watchdog'", 1 min |
| Counter runs out (WTCNT written) | phone restarts by itself into a normal start; RST_STAT 0x00800000 (bit 23), boot loader reset_reason 3 |
| Kernel crash (`sysrq c`) | Download mode, 5 of 5: two plain, one each with INFORM3 = 0x12345670, that plus `panic=1`, and the watchdog due after 1.5 s |

The crash: USB drops 0.13 s after it, much earlier than any watchdog. The boot loader starts normally only after a watchdog reset (RST_STAT bits 20, 22 to 26) or a
restart command with a known mark in INFORM3 (S-Boot 0xb92e0, 0xb93cc).

First explanation, **wrong**: the panic notifier of the imported ABOX driver. `sae` (8fd871082) without it: still Download mode, USB drops after 0.06 s. Not kept.

**Cause: our own `a50_diag.c`.** At a panic it copies the kernel log to the DSS buffer (0xf9010000), writes 0x12345671 (Download) to INFORM3 and resets. That was
needed for the first boots. Changed in befd9d0e6: the mark is "normal"; in the first 60 s after the start it stays "Download", so that a broken test image does not
restart for ever.

**The crash log can be read after the restart** (`tools/m18/crashlog.py`, through /dev/mem). The log of the `sae` crash is complete up to the last line. The
earlier statement "6.18 keeps no crash log" is wrong; it holds only for hangs without a panic.

**`saf`** = `sad` + this change, kernel befd9d0e6, BOOT c1ffb4fce124760b, DT d5af58e52c224e5e. Flash checks: chain rc 0, 0 faults, sound and JPEG pass; photo fails in
the dark. Crash 94 s after the start: USB is back after 33 s, normal start, crash log complete. A hang without a panic was not provoked; the way it takes (counter
runs out, reset, normal start) was tested on `sad`.
