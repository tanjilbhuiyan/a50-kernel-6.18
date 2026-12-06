#!/bin/bash
# Build against the populated M1.1 cache without making changes to it.
set -euo pipefail
cd "$(dirname "$0")/../../.."
output=src/m12/m13-stock-rtc-wire-kernel
trace_patch=reference/m13-power/m13-test-patches/m13rtc-stock-wire.patch
mkdir "$output"
docker run --rm --network none --cpus=4 \
    -v a50-ksrc:/stock:ro -v "$PWD/$output:/src/kernel/src" \
    -v "$PWD/$trace_patch:/trace.patch:ro" a50-halium-build bash -ec '
    test "$(git -C /stock rev-parse HEAD)" = bec0c2aff1ee8a02ac9f582d60fe611f1d2bc939
    cd /src/kernel/src
    cp -a --reflink=auto /stock/. .
    patch --dry-run -p1 < /trace.patch
    patch -p1 < /trace.patch
    export PATH=/src/kernel/src/toolchain/bin:$PATH
    export SOURCE_DATE_EPOCH=1763150940 KBUILD_BUILD_USER=a50-halium KBUILD_BUILD_HOST=reproducible
    export KBUILD_BUILD_VERSION=1 PLATFORM_VERSION=12.0.0
    export KBUILD_BUILD_TIMESTAMP="$(date -u -d @1763150940 "+%a %b %e %H:%M:%S UTC %Y")"
    make -j4 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- \
        CC=clang HOSTCC=clang HOSTCXX=clang++ AR=llvm-ar NM=llvm-nm LD=ld.lld \
        OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip KCFLAGS=-Wno-error \
        LOCALVERSION=" - Mint-user 1763150940" Image
    cmp /stock/.config .config
    grep -q -- "-DANDROID_VERSION=120000 -DANDROID_MAJOR_VERSION=s" drivers/soc/samsung/acpm/.acpm_ipc.o.cmd
    '
baseline=baseline/ut-26.04-2026-10-19-aa17rf2/boot.img
image=src/m12/boot-m13rtc-stock-wire.img
printf '%s  %s\n' 7d5855efd34e01f09659c7d47ecb0773c30f2acc7443ee87181a0536804086c5 "$baseline" | sha256sum -c
python3 -I src/a50-halium/build/pack-boot-image.py "$baseline" "$output/arch/arm64/boot/Image" - "$image"
sha256sum "$image" "$baseline" "$trace_patch" \
    "$output/.config" "$output/arch/arm64/boot/Image" \
    tools/m12/m13-stock-rtc/{build-wire-test.sh,run-wire-test.sh} \
    tools/m24_preflight.sh > reference/m13-power/m13rtc-stock-wire-inputs.sha256
