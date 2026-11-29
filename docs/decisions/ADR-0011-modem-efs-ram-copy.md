# ADR-0011 — Give the modem a RAM copy of its EFS files, read once from a transient read-only mount

Status: **Accepted** (2026-11-29, owner: "Read-only copy in RAM (Recommended)")

## Context
CLAUDE.md rule 5 forbids touching EFS, and the 6.18 runtime mounts neither EFS nor CPEFS (M6.4). ADR-0009 already
allows one exception: a transient read-only mount to read two address files. M11.1 found how the stock modem uses
EFS (`log/2026-11-29-M11.1-modem-contract.md`, `reference/m11-modem/m111-stock-reads.txt`):
- Stock mounts EFS (`sda3`, `/mnt/vendor/efs`) ext4 read-write with `errors=panic`
  (`reference/stock-vendor/etc_fstab.exynos9610`). CPEFS is mounted too, but holds only `lost+found`.
- At boot `cbd` validates the CP's NV data against `nv_data.bin` and `nv_data.bin.md5` before the CP can run. Every
  6.18 boot logs `cbd: start_shannon310_boot: NV validation TIMEOUT`.
- While running, the CP sends NV updates over `/dev/umts_rfs0`, which `rild` writes into EFS (`nv_data.bin`,
  `nv.log`).
- The modem-owned EFS files are all radio-owned: `nv_data.bin`, `nv_data.bin.md5`, `nv.log`, `mps_code.dat`,
  `factory.prop`, `telephony.prop`. EFS also holds other services' data (`DAK`, `prov`, `prov_data`, `root`, `taas`,
  `tee`, `wifi`, `bluetooth`), which the modem does not need.

Without the NV data the CP cannot boot, so S7 is unreachable. Mounting EFS read-write would put the phone's unique
NV/IMEI data at risk from a kernel that is still under test.

## Decision
On 6.18, until M11 is replaced by a newer ADR:
1. A per-boot runtime hook mounts the EFS partition **read-only with `noload`** (no journal replay) and
   `nodev,nosuid,noexec` at a private directory, exactly as ADR-0009 does.
2. It copies only the six radio-owned modem files listed above, keeping their owner, group and mode, into a private
   size-limited tmpfs. It then unmounts EFS immediately.
3. That tmpfs is presented to the Android container at `/mnt/vendor/efs`, so `cbd` and `rild` read the real NV data and
   their writes land in RAM. All writes are discarded at shutdown, and EFS is never written, created, renamed or
   remounted read-write.
4. SEC_EFS, CPEFS and every other EFS file stay untouched. ADR-0009 still reads only its two address files.
5. No log, collector or published file may contain the contents of these files, or the IMEI/IMSI/ICCID derived from
   them.

## Consequences
- The modem can pass NV validation and run with its real factory NV data, while EFS stays byte-identical. Stock (4.14)
  keeps using the real EFS.
- NV changes the CP makes during a 6.18 session are lost at reboot. Each 6.18 boot starts again from the stored
  factory data. If a carrier or network NV update ever needs to persist, it must be done on stock.
- The copy holds unique identifiers in RAM on the phone only. Implementation and tests must treat it like the TFA
  calibration value: names only, never contents.
- Implementation belongs to M11.2/M11.3 (runtime hook in the next runtime version). The exact container path and
  ordering against `cbd` are verified there.

## Later decisions
- [ADR-0012](ADR-0012-modem-efs-hidden-nv-files.md) (2026-11-29) extends decision item 2 to the three hidden radio-owned
  NV files (`.nv_data.bak`, `.nv_data.bak.md5`, `.nv_state`): nine files in total. Everything else here is unchanged.
