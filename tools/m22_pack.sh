#!/bin/bash
# M2.2: pack the first-light boot.img from the built Image.
#   tools/m22_pack.sh IMAGE OUT_IMG
# Header + addresses are copied from the baseline boot.img (donor); kernel = IMAGE (uncompressed, see M1.4);
# ramdisk = a 119-byte cpio.gz holding only /a50-marker (so the init can show whether S-Boot passed a ramdisk).
set -euo pipefail
IMAGE=${1:?usage: m22_pack.sh IMAGE OUT_IMG}; OUT=${2:?}
REPO=$(cd "$(dirname "$0")/.." && pwd)
DONOR="$REPO/baseline/ut-26.04-2026-10-19-aa17rf2/boot.img"   # pinned: baseline/ also holds the pre-flash snapshot
# Review M2-R3: the donor is verified, the packer is the pinned public one (tools/reproduce_m6.py pack_boot, the same
# bytes as the old sibling-checkout packer), and OUT_IMG appears only after the image passed the size check.
[ "$(sha256sum "$DONOR" | cut -c1-64)" = 7d5855efd34e01f09659c7d47ecb0773c30f2acc7443ee87181a0536804086c5 ] \
  || { echo "E: donor $DONOR does not match the pinned baseline boot.img" >&2; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
TMP=$(mktemp -p "$(dirname "$(realpath -m "$OUT")")" .m22_pack.XXXXXX); trap 'rm -rf "$T" "$TMP"' EXIT
python3 -I -c 'import sys; sys.path.insert(0, sys.argv[1]); import reproduce_m6 as r; from pathlib import Path as P
r.pack_boot(P(sys.argv[2]), P(sys.argv[3]), P(sys.argv[4]), P(sys.argv[5]))' "$REPO/tools" "$DONOR" "$IMAGE" "$TMP" "$T"
SZ=$(stat -c %s "$TMP"); [ "$SZ" -le 57671680 ] || { echo "E: image is $SZ B, over the 57671680 B BOOT limit; $OUT not written" >&2; exit 1; }
mv -f "$TMP" "$OUT"
echo "size $SZ B (limit 57671680), sha256 $(sha256sum "$OUT" | cut -c1-64)"
