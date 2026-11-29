# ADR-0012 — Include the hidden NV backup files in the modem EFS RAM copy

Status: **Accepted** (2026-11-29, owner: "Add the 3 files (Recommended)"). Extends [ADR-0011](ADR-0011-modem-efs-ram-copy.md) decision item 2.

## Context
ADR-0011 listed the six radio-owned modem files seen in the M11.1 stock read, which used `ls -l` and so hid dot-files.
Before M11.2 boot test M2, a names-only `ls -la` of stock `/mnt/vendor/efs` (no contents;
`reference/m11-modem/m112m2-stock-efs-names.txt`) showed three more radio-owned files:
- `.nv_data.bak`: 1 048 576 B, the same size as `nv_data.bin` (NV backup);
- `.nv_data.bak.md5`: 32 B;
- `.nv_state`: 1 B.

Samsung's `cbd` normally uses the backup and its checksum to validate and restore `nv_data.bin`. Whether this cbd
build needs them is unverified, so leaving them out could make M3 fail for a reason unrelated to the kernel.

## Decision
The ADR-0011 RAM copy covers **nine** radio-owned files:
- `nv_data.bin`, `nv_data.bin.md5`, `nv.log`, `mps_code.dat`, `factory.prop`, `telephony.prop`;
- `.nv_data.bak`, `.nv_data.bak.md5`, `.nv_state`.

Every other rule of ADR-0011 is unchanged:
- EFS is mounted read-only with `noload`, never written, and unmounted at once.
- Writes land only in the RAM tmpfs and are discarded at reboot.
- The contents and any derived identifiers are never logged or published.
- Other EFS directories, including the radio-owned `root/`, stay outside the copy.

## Consequences
- About 2.1 MB in total (sizes from the listing), inside the 4 MiB tmpfs limit, which `tools/m11/efs_modem_copy.sh`
  checks before copying.
- cbd sees the same NV set as on stock. Any NV restore it performs happens in RAM only.
