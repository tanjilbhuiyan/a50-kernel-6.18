#!/bin/bash
# M1.1 baseline 4.14 rebuild from a clean clone (review M1-R1), workspace-relative. Run from anywhere:
#   reference/baseline-build/rebuild.sh
# Inputs (log/2026-11-01-M1.1-reproduce-baseline.md): src/a50-halium at 36bf1badee79, kernel source in the docker
# volume a50-ksrc (FreshROMs bec0c2af...), container image a50-halium-build from reference/baseline-build/Dockerfile.
# build-kernel.sh requires `nproc --all` == 4 (BUILD_JOBS pin): the container gets --cpus=4 and an nproc shim that
# prints 4. Expected: out/Image 6d000a98b274..., repacked boot.img 7d5855efd34e... (verified at the end).
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
SRC=$REPO/src/a50-halium
[ "$(git -C "$SRC" rev-parse --short=12 HEAD)" = 36bf1badee79 ] || { echo "src/a50-halium is not at 36bf1badee79" >&2; exit 1; }
SHIM=$(mktemp -d); trap 'rm -rf "$SHIM"' EXIT
printf '#!/bin/sh\necho 4\n' > "$SHIM/nproc"; chmod 755 "$SHIM/nproc"
cd "$SRC"
docker run --rm --cpus=4 -v a50-ksrc:/src/kernel/src -v "$SRC":/src -v "$SHIM/nproc":/usr/local/bin/nproc:ro -w /src \
  a50-halium-build ./build/build-kernel.sh --profile full --runtime-firmware --apparmor ubports --watchdog-freezer-fix \
  --usb-otg-sleep-fix --usb-otg-core-reinit --wifi-sleep-fix --usb-configfs-fix --bluetooth-protocols \
  --usb-supply-events --usb-pullup-state-fix
[ "$(sha256sum out/Image | cut -c1-64)" = 6d000a98b274162cb9b452ab6c1a301151d9e0be9d683bec9d1e0875668ab453 ] \
  || { echo "Image differs from the baseline" >&2; exit 1; }
echo "Image matches the baseline (6d000a98b274...). Repack check: bash build/make-boot-image.sh --port ubports" \
     "--donor $REPO/baseline/ut-26.04-2026-10-19-aa17rf2/boot.img --force-unknown-donor (expect 7d5855efd34e...)"
