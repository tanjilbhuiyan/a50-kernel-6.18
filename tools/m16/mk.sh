#!/bin/bash
# Fast compile check for the M16 sensor/GNSS directories using a build tree seeded from m15v.
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT=${OUT:-$ROOT/src/m10/m16-out}
KERNEL=${KERNEL:-$ROOT/src/m14/gpu-ondemand-kernel}
ack=$ROOT/src/ack-6.18
clang=$ack/prebuilts/clang/host/linux-x86/clang-r584948c
export PATH="$OUT/shim:$clang/bin:$ack/prebuilts/kernel-build-tools/linux_musl-x86/bin:$ack/prebuilts/build-tools/linux-x86/bin:$PATH"
export LIBCLANG_PATH=$clang/lib
unset LOCALVERSION KCONFIG_CONFIG KCONFIG_ALLCONFIG KBUILD_OUTPUT KCFLAGS KCPPFLAGS KRUSTFLAGS KBUILD_EXTRA_SYMBOLS
if [ ! -d "$OUT" ]; then
  mkdir -p "$OUT/shim"
  ln -sf "$ack/prebuilts/build-tools/linux-x86/bin/gavinhoward-bc" "$OUT/shim/bc"
  cp "$ROOT/src/m10/m15v-out/.config" "$OUT/.config"
  cat >> "$OUT/.config" <<'CFG'
CONFIG_NANOHUB=y
CONFIG_NANOHUB_MAILBOX=y
CONFIG_SENSORS_SSP=y
CONFIG_SENSORS_SSP_A50=y
CONFIG_SENSORS_SSP_GYROFILE_FOR_MAG=y
CONFIG_SENSORS_TC3XXK=y
CONFIG_SENSORS_SSP_ACCELOMETER=y
CONFIG_SENSORS_SSP_GYROSCOPE=y
CONFIG_SENSORS_SSP_MAGNETIC=y
CONFIG_SENSORS_SSP_PROXIMITY=y
CONFIG_SENSORS_SSP_LIGHT=y
CFG
  make -C "$KERNEL" -j16 ARCH=arm64 LLVM=1 O="$OUT" olddefconfig >/dev/null 2>&1 || echo "olddefconfig failed"
fi
exec make -C "$KERNEL" -j16 ARCH=arm64 LLVM=1 O="$OUT" \
  RUSTC="$ack/prebuilts/rust-toolchain/linux-x86/1.91.1.p3/bin/rustc" \
  BINDGEN="$ack/prebuilts/clang-tools/linux-x86/bin/bindgen" "$@"
