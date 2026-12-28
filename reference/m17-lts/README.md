# Linux 6.18.70 for the Galaxy A50 (image ryp, 2026-12-28)

- `ryp-patches/`: 284 patches for Google's `android17-6.18-lts` at commit `8591b9b10` (Merge 6.18.70). Checked: they give the
  same source tree as the kernel on the phone (tree `25c1e72e488c50b03ea403b5ae2391afd48b78e6`).
- `ryp.config`: the kernel options. `CONFIG_INITRAMFS_SOURCE` is emptied; the image on the phone has the Ubuntu Touch start-up
  files built in, see `tools/review/build_rve.py` (tag `ryp`).
- `ubuntu-touch/`: our one change on top of `bf5cf74` of github.com/sadatdaniel/a50-ubuntu-touch, for the daily of 23 December.

```sh
git clone https://android.googlesource.com/kernel/common a50-linux && cd a50-linux
git checkout 8591b9b10
git am --keep-cr /path/to/reference/m17-lts/ryp-patches/*.patch
mkdir -p ../out && cp /path/to/reference/m17-lts/ryp.config ../out/.config
make O=../out ARCH=arm64 LLVM=1 olddefconfig
make O=../out ARCH=arm64 LLVM=1 -j"$(nproc)"
```

The options build three Samsung firmware files into the kernel (`CONFIG_EXTRA_FIRMWARE`). They are not in this repository: take
them from your own phone or stock firmware, put them in the folder of `CONFIG_EXTRA_FIRMWARE_DIR`, or empty the option for a
compile test. The commands above were not run as written; the image was built with `build_rve.py`.

Compiler: Android clang r596125, rustc 1.91.1. Deep sleep does not work, see `docs/13-known-issues.md`.
