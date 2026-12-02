#!/usr/bin/env python3
"""M12.5 B: the I9 runtime (tools/m11/make_i9_runtime.py) without the M5.4 usb-moded override.

The I6 init writes /run/usb-moded/99-a50-m54.conf with USB_MODED_ARGS="-f -r" ("Forcing USB state to connected
always", M5.4). Now that the kernel reports a real `usb` power supply (M12.5 A), usb-moded must run from the cable state
instead. I10 drops that file (the mkdir stays) and writes reference/m12-power/i10-init-delta.patch.
"""
from pathlib import Path
import difflib, hashlib, subprocess, sys

repo = Path(__file__).resolve().parents[2]
subprocess.run([sys.executable, '-I', str(repo / 'tools/m11/make_i9_runtime.py')], check=True, stdout=subprocess.DEVNULL)
base = repo / 'src/m11/i9-runtime'
out = repo / 'src/m12/i10-runtime'
(out / 'payload').mkdir(parents=True, exist_ok=True)
init_entry = [e for e in (base / 'initramfs.list').read_text().splitlines() if e.startswith('file /init ')][0]
original = (base / 'halium-init-runtime').read_text()
line = "printf 'USB_MODED_ARGS=\"-f -r\"\\n' > \"${rootmnt}/run/usb-moded/99-a50-m54.conf\"\n"
assert original.count(line) == 1, 'usb-moded override line not found'
updated = original.replace(line, '# M12.5 I10: no usb-moded -f -r override; usb-moded uses the real cable state.\n')
(out / 'halium-init-runtime').write_text(updated)
subprocess.run(['sh', '-n', str(out / 'halium-init-runtime')], check=True)
entries = (base / 'initramfs.list').read_text().splitlines()
entries[entries.index(init_entry)] = init_entry.replace(str(base / 'halium-init-runtime'),
                                                      str(out / 'halium-init-runtime'), 1)
(out / 'initramfs.list').write_text('\n'.join(entries) + '\n')
(repo / 'reference/m12-power/i10-init-delta.patch').write_text(''.join(difflib.unified_diff(
    original.splitlines(True), updated.splitlines(True),
    fromfile='halium-init-runtime (I9)', tofile='halium-init-runtime (I10)')))
for p in sorted(out.rglob('*')):
    if p.is_file():
        print(hashlib.sha256(p.read_bytes()).hexdigest()[:16], p.relative_to(repo))
