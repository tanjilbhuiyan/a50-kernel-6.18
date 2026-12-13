#!/bin/bash
# Reuse the m143c kernel and ramdisk. Rebuild only the DT with stock CPU OPPs in Hz.
set -euo pipefail
cd "$(dirname "$0")/../.."
tree=${A50_KERNEL:-src/m14/cpu-opp-hz-kernel}
base=src/m10/m143c-out
out=$PWD/src/m10/m143d-out
ack=$PWD/src/ack-6.18
dtb=arch/arm64/boot/dts/exynos/exynos9610-a50-gpu.dtb
source_file=arch/arm64/boot/dts/exynos/exynos9610.dtsi
test -z "$(git -C "$tree" status --porcelain)"
test "$(git -C "$tree" rev-parse HEAD^)" = 6a188b9251e58f28c114aeb59b333f700a1f6400
test "$(git -C "$tree" diff --name-only HEAD^ HEAD)" = "$source_file"
test ! -e src/m10/boot-m143d.img && test ! -e src/m10/dt-m143d.img
mkdir "$out"
cp "$base/.config" "$out/.config"
export PATH="$PWD/$base/shim:$ack/prebuilts/clang/host/linux-x86/clang-r584948c/bin:$ack/prebuilts/kernel-build-tools/linux_musl-x86/bin:$ack/prebuilts/build-tools/linux-x86/bin:$PATH"
make -C "$tree" -j16 ARCH=arm64 LLVM=1 O="$out" \
    RUSTC="$ack/prebuilts/rust-toolchain/linux-x86/1.91.1.p3/bin/rustc" \
    BINDGEN="$ack/prebuilts/clang-tools/linux-x86/bin/bindgen" \
    olddefconfig exynos/exynos9610-a50-gpu.dtb
cmp "$base/.config" "$out/.config"
cp src/m10/boot-m143c.img src/m10/boot-m143d.img
python3 -I tools/dt_table.py build reference/stock-images/dt.img src/m10/dt-m143d.img --set "0=$out/$dtb"
sha256sum src/m10/{boot-m143c.img,boot-m143d.img,dt-m143d.img} "$out/$dtb"
