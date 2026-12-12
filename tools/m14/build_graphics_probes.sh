#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
ndk_bin=${A50_NDK_BIN:-src/ack-6.18/prebuilts/ndk-r27/toolchains/llvm/prebuilt/linux-x86_64/bin}
out=${1:-src/m14/probes}
mkdir -p "$out"
"$ndk_bin/aarch64-linux-android30-clang" -std=c11 -O2 -Wall -Wextra -Werror \
    tools/m14/gles_probe.c -lEGL -lGLESv2 -o "$out/a50-gles-probe"
"$ndk_bin/aarch64-linux-android30-clang" -std=c11 -O2 -Wall -Wextra -Werror \
    tools/m14/vulkan_probe.c -lvulkan -ldl -o "$out/a50-vulkan-probe"
sha256sum "$out/a50-gles-probe" "$out/a50-vulkan-probe"
