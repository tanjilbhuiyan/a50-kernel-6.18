#!/bin/bash
# build-usb-image.sh: the baseline BOOT image (stock 4.14 kernel, unchanged) with one addition to its start script: usb-moded brings up the
# USB network by itself, so that the phone is reachable over the cable. Wi-Fi on stock is not reliable. Nothing is written to the phone's system.
# The changed /init is a second archive behind the original ramdisk; the kernel unpacks both, the later file wins.
set -euo pipefail
cd "$(dirname "$0")/../../.."
base=baseline/ut-26.04-2026-10-19-aa17rf2/boot.img; kernel=${1:--} out=${2:-src/m13/boot-stock-usb.img}  # with a KERNEL file: that one instead of the stock kernel
printf '%s  %s\n' 7d5855efd34e01f09659c7d47ecb0773c30f2acc7443ee87181a0536804086c5 "$base" | sha256sum -c --quiet
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
python3 -I - "$base" "$w" <<'P'
import gzip, struct, sys
d = open(sys.argv[1], 'rb').read(); ks, _, rs = struct.unpack('<3I', d[8:20]); ps = struct.unpack('<I', d[36:40])[0]
o = ps + (ks + ps - 1) // ps * ps; r = d[o:o + rs]; open(sys.argv[2] + '/ramdisk', 'wb').write(r); c = gzip.decompress(r); p = 0
while True:  # newc archive: find /init
    f = [int(c[p + 6 + 8 * i:p + 14 + 8 * i], 16) for i in range(13)]; n = c[p + 110:p + 110 + f[11] - 1].decode()
    b = (p + 110 + f[11] + 3) & ~3
    if n in ('init', './init'): break
    assert n != 'TRAILER!!!'; p = (b + f[6] + 3) & ~3
s = c[b:b + f[6]].decode(); a = 'exec busybox switch_root ${rootmnt} ${init} "$@"'; assert s.count(a) == 1
s = s.replace(a, 'mkdir -p "${rootmnt}/run/usb-moded"\nprintf \'USB_MODED_ARGS=-f\\n\' > "${rootmnt}/run/usb-moded/90-force-pc.conf"\n' + a)
import os; os.mkdir(sys.argv[2] + '/x'); open(sys.argv[2] + '/x/init', 'w').write(s); os.chmod(sys.argv[2] + '/x/init', 0o755)
P
sh -n "$w/x/init"; touch -d @0 "$w/x/init"
(cd "$w/x" && echo init | cpio -o -H newc -R 0:0 --reproducible --quiet | gzip -9n) > "$w/add"
truncate -s %4 "$w/ramdisk"; cat "$w/ramdisk" "$w/add" > "$w/new"
python3 -I src/a50-halium/build/pack-boot-image.py "$base" "$kernel" "$w/new" "$out" | grep -E "size|sha256"
