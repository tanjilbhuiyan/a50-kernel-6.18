#!/bin/bash
# build-apmlog-kernel.sh: the stock kernel whose APM event log can be switched on (stock-apmlog.patch); then build-usb-image.sh KERNEL OUT
set -euo pipefail
cd "$(dirname "$0")/../../.."
output=${1:-src/m13/stock-apmlog-kernel}
trace_patch=reference/m13-power/m13-test-patches/stock-apmlog.patch
mkdir "$output"
docker run --rm --network none --cpus=14 \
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
    make -j14 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- \
        CC=clang HOSTCC=clang HOSTCXX=clang++ AR=llvm-ar NM=llvm-nm LD=ld.lld \
        OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip KCFLAGS=-Wno-error \
        LOCALVERSION=" - Mint-user 1763150940" Image
    cmp /stock/.config .config
    grep -q -- "-DANDROID_VERSION=120000 -DANDROID_MAJOR_VERSION=s" drivers/soc/samsung/acpm/.acpm_ipc.o.cmd
    '
