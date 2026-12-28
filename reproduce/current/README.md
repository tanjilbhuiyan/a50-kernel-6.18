# Build the current A50 kernel (image `ryp`)

This is the kernel that runs on the project's phone since 2026-12-28: Linux 6.18.70 (ACK `android17-6.18-lts`) with all 284
A50 patches, the full configuration and the embedded Halium start-up. This folder always holds the newest published kernel.
The builder needs no private file and never touches a phone.

## Build

x86-64 Linux, about 30 GB free, no spaces in the path. On Ubuntu/Debian:

```sh
sudo apt-get install build-essential git curl python3 patch cpio zstd \
    libssl-dev libelf-dev zlib1g-dev flex bison rsync
git clone https://github.com/tanjilbhuiyan/a50-kernel-6.18.git
cd a50-kernel-6.18
python3 -I tools/reproduce_a50.py --jobs 16
```

It downloads the kernel and the toolchains at fixed revisions, two public files and three firmware files from Samsung's
published 4.14 source, and checks every one of them against `sources.lock.json`. Then it applies `patches/`, checks that
the source tree is the tested one (`25c1e72e488c…`), runs the storage-guard tests and compiles.

Results in `src/reproduce-current/`:

| File | What | Check |
|---|---|---|
| `boot.img` | Kernel with the embedded start-up, for the BOOT partition | hash differs per folder, see below |
| `out/arch/arm64/boot/dts/exynos/exynos9610-a50-gpu.dtb` | Device tree | must equal the tested one |
| `out/usr/initramfs_data.cpio` | Embedded start-up | must equal the tested one |
| `dt.img`, `dtbo.img` | The two device-tree partitions, only with the option below | must equal the tested ones |

The configuration is stored inside the kernel and contains the path of your folder, so `boot.img` gets another hash than
ours (`629e80eaef609d17…`). Source, device tree, start-up and configuration are compared instead.

## The two device-tree partitions

The kernel starts only together with its own `dt.img` and `dtbo.img`. They are your phone's stock images with one entry
replaced. Samsung's images are not in this repository. Take `dt.img` and `dtbo.img` (8 MiB each) from your own stock
firmware **A505FDDS9CWA2** or from a backup of your phone, and pass both:

```sh
python3 -I tools/reproduce_a50.py --jobs 16 --stock-dt /path/dt.img --stock-dtbo /path/dtbo.img
```

Images of another firmware version are refused.

## Before you flash

> [!WARNING]
> Experimental, SM-A505F only, at your own risk. Tested on one phone. Keep your stock `boot.img`, `dt.img` and
> `dtbo.img` at hand: flashing them back is the way out. Read [the workflow](../../docs/06-workflow.md) first.

The phone needs an unlocked bootloader, the unchanged vendor partition of A505FDDS9CWA2 and Ubuntu Touch 26.04 for the
A50. BOOT, DTB and DTBO are flashed together, in Download mode:

```sh
heimdall flash --DTB dt.img --DTBO dtbo.img --BOOT boot.img
```

## What works and what does not

See [the parity register](../../docs/11-parity.md). Works: screen, touch, GPU, Wi-Fi, Bluetooth, sound, modem, storage, memory
card, sensors, video codec, JPEG, front and rear camera, flash, Waydroid start. The main gaps: deep sleep does not wake up
([KI-01](../../docs/13-known-issues.md), so sleep stays off and the battery drains faster with the screen off), no GPS position
yet, no headset support, no USB host mode, wide and depth cameras give dark pictures.

A few fixes are files in Ubuntu Touch, not in the kernel. The first two are in the matching system image, see
[our Ubuntu Touch repository](https://github.com/tanjilbhuiyan/a50-ubuntu-touch/tree/a50-618-daily):
[automatic brightness](../../tools/m16/repowerd/), [memory card in the File Manager](../../tools/ut/media-link/) and the
prepared [access to the video codec](../../tools/ut/video-codec/) (not installed on our phone yet).

The patches marked `TEST ONLY` are part of what was tested and stay in until the clean-up in M18.
`efs_modem_copy.sh` here is the version inside the tested image; `tools/m11/efs_modem_copy.sh` is newer and not yet
tested on the phone.
