#!/bin/bash
# M1.2 plain GKI build with make (cross-check of the Kleaf build), workspace-relative (review M1-R1).
#   reference/ack-build/make-gki.sh            output: src/ack-6.18/out/make-gki
# The host has no bc; Kbuild needs one, so a private shim points at the ACK prebuilt gavinhoward-bc.
# Expected Image hashes: reference/ack-build/images-make.txt.
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
ACK=$REPO/src/ack-6.18
CLANG=$ACK/prebuilts/clang/host/linux-x86/clang-r584948c/bin
RUST=$ACK/prebuilts/rust-toolchain/linux-x86/1.91.1.p3/bin
for p in "$CLANG/clang" "$RUST/rustc" "$ACK/prebuilts/build-tools/linux-x86/bin/gavinhoward-bc"; do
  [ -x "$p" ] || { echo "missing prebuilt: $p (repo sync src/ack-6.18)" >&2; exit 1; }
done
SHIM=$(mktemp -d); trap 'rm -rf "$SHIM"' EXIT
ln -s "$ACK/prebuilts/build-tools/linux-x86/bin/gavinhoward-bc" "$SHIM/bc"
export PATH=$SHIM:$CLANG:$RUST:$ACK/prebuilts/kernel-build-tools/linux_musl-x86/bin:$ACK/prebuilts/build-tools/linux-x86/bin:$PATH
export KBUILD_BUILD_USER=kleaf KBUILD_BUILD_HOST=build-host
cd "$ACK/common"
M="make -j16 ARCH=arm64 LLVM=1 LLVM_IAS=1 O=$ACK/out/make-gki RUSTC=$RUST/rustc BINDGEN=$ACK/prebuilts/clang-tools/linux-x86/bin/bindgen RUSTFMT=$RUST/rustfmt"
$M gki_defconfig
$M Image Image.gz
