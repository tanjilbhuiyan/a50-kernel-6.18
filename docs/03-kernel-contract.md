# 03 — Kernel contract: what the new kernel MUST provide

The new kernel is correct when every consumer below gets what it got from
the baseline kernel. Three consumers: (1) Ubuntu Touch / Halium userspace,
(2) the **stock vendor partition** (closed Android 11 binaries), (3) S-Boot.

## 1. Halium / Ubuntu Touch requirements

- Authoritative checker: `reference/halium-check-kernel-config.sh`
  (from Halium `halium-boot`, 244 `CONFIG_` options). Run it against every
  candidate `.config`. Owner's M5.1 clarification (2026-11-10): options
  available in 6.18 must be enabled as needed or replaced natively, with
  removed/unavailable and intentionally replaced legacy options recorded.
  The accepted modern config has 89 legacy-checker differences; M5.4's
  comparison shows no new discrepancy. See `log/2026-11-10-M5.1-halium-config.md`
  and `reference/m54-usb-ssh/checker-review.txt`. Broader checker review is deferred.
- Additionally required by this port (from baseline behaviour):
  `CONFIG_SECURITY_APPARMOR` (UT confinement), `CONFIG_BLK_DEV_LOOP` with
  `loop.max_part=7`, ext4, `CONFIG_DEVTMPFS`, namespaces + cgroups for LXC,
  `CONFIG_USB_CONFIGFS*` gadget functions (rndis, adb/ffs, mtp, mass_storage),
  `CONFIG_PSTORE_RAM`.
- cmdline must be built in (`CONFIG_CMDLINE`, S-Boot drops header cmdline);
  must NOT contain `systempart=` (we use the `/data/ubuntu.img` layout).

## 2. Stock vendor ABI (closed binaries, never modified)

Source of truth: `reference/stock-vendor/` (ueventd.rc, init/*.rc, manifest,
HAL lists, firmware list). 157 device-node rules in `dev-nodes-ueventd.txt`.

### 2a. Android core kernel interfaces

| Interface | Used by | In ACK android17-6.18 | Action |
|---|---|---|---|
| binder, hwbinder, vndbinder (binderfs) | all HALs, Halium LXC | ✅ `drivers/android/` | config only |
| ashmem | libcutils (Android 11) | ✅ but **Rust** (`ashmem.rs`, `depends on SHMEM && RUST`) | Rust toolchain in build |
| **ION** (`/dev/ion`, Samsung heaps, `ion_fdt_exynos`) | gralloc.exynos9610, hwcomposer, camera, codec | ❌ removed (only dma-buf `system_heap`, `cma_heap`) | **port legacy ION as staging driver + Exynos heaps** (M6) |
| sync_file / sw_sync | HWC, gralloc fences | ✅ | config |
| wakelocks (`/sys/power/wake_lock`) | Halium, RIL | ✅ `CONFIG_PM_WAKELOCKS` | config |
| uevent / ueventd semantics | container init | ✅ | — |

### 2b. Samsung device ABIs (must match 4.14 ioctls/sysfs exactly)

Capture method for each: on the baseline, record which process opens which
node and which ioctl numbers it issues (M1 task "contract capture").

| Device node(s) | Driver (4.14) | Vendor consumer | Needed for |
|---|---|---|---|
| `/dev/mali0` (`/dev/mali` rule) | Mali kbase **r26p0** | libGLES_mali, vulkan.universal9610 | S2 |
| `/dev/graphics/fb*`, DECON/DPP ioctls | `video/fbdev/exynos/dpu20` | hwcomposer.exynos9610 | S2 |
| `/dev/ion`, `/dev/ionfd2phys` | ION + exynos heaps | gralloc, HWC, codecs | S2 |
| `/dev/g2d`, `/dev/fimg2d` | `gpu/exynos/g2d` | HWC (2D blits) | Not required for measured single-layer M7 path; other paths unverified ([M7.4 decision](../reference/m74-g2d/decision.md)) |
| `/dev/seiren`, ALSA cards, `/dev/ttyGS*` no | ABOX + tfa98xx | audio.primary/sec_primary | S6 |
| `/dev/scsc_*`, `/dev/mx_*`, wlan netdev `swlan0`/`wlan0` | `misc/samsung/scsc*`, `net/wireless/scsc` | wifi HAL, wpa_supplicant, BT HAL (`scsc_h4_`) | S4, S8 |
| `/dev/umts_{boot0,ipc0,ipc1,rfs0,csd,dm0,router,ramdump0,cass}`, `/dev/multipdp{,_hiprio}`; net `rmnet0-7`, `umts_dm0` (M11.1 stock reads; no `/dev/ipc`, `/dev/smd`, `/dev/drb` on stock) | `misc/modem_v1`, `mcu_ipc`, `shm_ipc` | cbd (CP boot daemon), RIL (both 64-bit) | S7 |
| `/dev/ssp_*`, iio devices | sensorhub / nanohub | sensors HAL | stretch |
| `/dev/video*`, `/dev/v4l-subdev*`, `/dev/media*` | fimc-is2, MFC, scaler | camera provider, OMX | stretch |
| `/dev/tzdev`, `/dev/mobicore*` | TEE | keymaster, gatekeeper, TLC services | out of scope unless a DoD item needs it |
| `/sys/class/power_supply/*` (battery, usb, ac, otg) | sec_battery, sm5713 | health HAL, usb-moded, upower | S5, S9 |

**Measured on the baseline (M1.3, `reference/contract/README.md`):**
Mali kbase r26p0 ioctls (JOB_SUBMIT, MEM_*, FENCE_VALIDATE) from the host-side GL clients; ION only via `ION_IOC_ALLOC` + `ION_IOC_HEAP_QUERY`
on `/dev/ion` (gralloc), then **Samsung-only `DMA_BUF_IOCTL_TRACK/UNTRACK`** on `dmabuf_ion` fds and `SYNC_IOC_MERGE`; display through
`S3CFB_WIN_CONFIG` (1040 B), `S3CFB_POWER_MODE`, `S3CFB_SET_VSYNC_INT`, `FBIOBLANK` on `/dev/graphics/fb0`; audio through standard ALSA
PCM/CTL ioctls from a **32-bit** HAL (compat ioctls required); modem through `IOCTL_MODEM_STATUS` on `/dev/umts_ipc0/1`; Bluetooth through
`/dev/scsc_h4_0` with no ioctls observed. Observed is not the same as needed: open-time ioctls were not captured.

### 2c. Firmware (loaded by drivers from `/vendor/firmware` or `/vendor/etc/wifi`)

33 files in `reference/stock-vendor/firmware-list.txt`: ABOX (`AP_AUDIO_SLSI.bin`,
`APBargeIn_*`, `APBiBF_*`), TFA9872 (`Tfa9872.cnt`, `tfadsp.bin`), MFC
(`mfc_fw.bin`), camera (`fimc_is_lib.bin`, `fimc_is_rta.bin`, setfiles), VIPX
(`calliope_*`), CHUB (`CC_*`). Wi-Fi firmware path:
`CONFIG_SCSC_CORE_FW_LOCATION="/vendor/etc/wifi"`. The runtime-firmware
baseline (aa17rf2) proves ABOX/TFA load at runtime without built-in blobs.

## 3. S-Boot constraints

- BOOT image: `ANDROID!` header v1, page 2048, kernel_addr `0x10008000`,
  tags `0x10000100`; **total ≤ 57,671,680 bytes**.
- DTB/DTBO come from their partitions (stock today). A new kernel will need
  our own DTB/DTBO (6.18 bindings differ) written to DTB/DTBO partitions;
  the stock ones stay in `reference/stock-images/` for rollback.
- Measured entry state of the baseline kernel (M2.4 control experiment, `log/2026-11-04-M2.4-diag-build.md`): S-Boot
  loads the Image at physical **0x80140000** (not 2 MiB-aligned), enters at EL1 with the MMU off, x0 = DTB
  0x8a000000, **x1 = 0x80000000, x2 = 0x140000, x3 = 0x80140000** (non-standard: arm64 normally wants x1-x3 = 0).
- HYPOTHESIS under test (M2.4 Test 5): the Samsung 4.14 Image header carries the magic 0xecefecef in the reserved field at
  offset 0x28 (head.S: "Magic number for proca ta"); all 6.18 images (zero there) were silently not started, the baseline
  with that magic was. Not confirmed until Test 5.
- S-Boot does **not** boot a gzip-compressed kernel (M1.4: bootloop at the Samsung logo); lz4 untested. Use an uncompressed `Image`; kernel size budget <= 46,876,672 B with the current ramdisk (`docs/07-risks.md` R1).

## 4. Debug contract

- Crash log across a reboot (M1.5 + correction, `log/2026-11-04-M1.5-ramoops.md`): on the baseline a panic reboot leaves
  `/proc/last_kmsg` readable with the full crash trace. It is the debug-snapshot `log_kernel` region
  0xf9010000/0x200000 (S-Boot writes its own boot log into its head). The baseline kernel zeroes the `log_pstore`
  region 0xf9d10000 at every boot, which is why pstore/ramoops there was empty (not evidence about S-Boot).
  Region proven to survive reset: `log_kernel`. Planned for 6.18: ramoops at 0xf9050000/0x1c0000 inside it
  (unverified until first light; the DT in the repo still carries an older, unproven 0x91388000 node).
- simple-framebuffer at `0xca000000`, 1080×2340 (format/stride unverified; M2).
