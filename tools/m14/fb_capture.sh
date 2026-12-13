#!/bin/sh
# Capture the phone framebuffer to a PNG so on-screen presentation can be judged without eyes.
# Usage: fb_capture.sh PHONE_IP OUT_PNG   (works on stock Android fb0 and on 6.18 fbdev)
set -eu
ip=${1:?usage: fb_capture.sh PHONE_IP OUT_PNG}
out=${2:?usage: fb_capture.sh PHONE_IP OUT_PNG}
timeout -k 3 60 ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171 \
    -o ConnectTimeout=8 "root@$ip" '
        set -eu
        for fb in /dev/graphics/fb0 /dev/fb0; do [ -e "$fb" ] && break; done
        [ -e "$fb" ] || { echo "no framebuffer device"; exit 1; }
        set -- $(tr ',' ' ' < /sys/class/graphics/fb0/virtual_size 2>/dev/null)
        width=${1:-1080}; height=${2:-2340}
        printf "fb=%s width=%s height=%s\n" "$fb" "$width" "$height" >&2
        dd if="$fb" bs=1 count=$((width * height * 4)) 2>/dev/null | gzip -1
    ' > "$out".gz
python3 - "$out" "$out.gz" <<'PY'
import gzip, struct, sys, zlib
from pathlib import Path
out = Path(sys.argv[1])
raw = gzip.decompress(Path(sys.argv[2]).read_bytes())
# detect geometry from the byte count (32 bpp)
w, h = 1080, 2340
if len(raw) != w * h * 4:
    for cw, ch in ((1080, 2340), (1080, 2341), (720, 1560)):
        if len(raw) == cw * ch * 4:
            w, h = cw, ch
            break
    else:
        raise SystemExit(f'unexpected framebuffer size {len(raw)}')
rows = []
for y in range(h):
    row = bytearray(b'\x00')
    base = y * w * 4
    for x in range(w):
        b, g, r, _ = raw[base + x * 4: base + x * 4 + 4]
        row += bytes((r, g, b))
    rows.append(bytes(row))
def chunk(tag, data):
    return struct.pack('>I', len(data)) + tag + data + struct.pack('>I', zlib.crc32(tag + data) & 0xffffffff)
png = (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
       + chunk(b'IDAT', zlib.compress(b''.join(rows), 6)) + chunk(b'IEND', b''))
out.write_bytes(png)
# variance of the exact centre block: a rendered window changes it, a flat background does not
cx, cy, half = w // 2, h // 2, 60
px = [raw[((cy + dy) * w + (cx + dx)) * 4:][:3] for dy in range(-half, half, 15) for dx in range(-half, half, 15)]
mean = [sum(p[i] for p in px) / len(px) for i in range(3)]
var = sum((p[i] - mean[i]) ** 2 for p in px for i in range(3)) / (len(px) * 3)
print(f'size={w}x{h} centre_mean={[round(m) for m in mean]} centre_var={var:.0f}')
PY
ls -l "$out" | cut -c30-80
rm -f "$out.gz"
