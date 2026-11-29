#!/usr/bin/env python3
"""M11.2 I8: the I7 runtime (tools/m11/make_i7_runtime.py) with tools/m11/prepare_policy.sh staged as
/a50/m64/prepare_policy.sh: the M6.4 device policy plus a read+mknod (no write) exception for the audited radio
partition, so the vendor cbd can read the CP firmware. The init script is unchanged. Writes src/m11/i8-runtime/.
"""
from pathlib import Path
import hashlib, subprocess, sys

repo = Path(__file__).resolve().parents[2]
subprocess.run([sys.executable, '-I', str(repo / 'tools/m11/make_i7_runtime.py')], check=True, stdout=subprocess.DEVNULL)
base = repo / 'src/m11/i7-runtime'
out = repo / 'src/m11/i8-runtime'
(out / 'payload').mkdir(parents=True, exist_ok=True)
entries = (base / 'initramfs.list').read_text().splitlines()
pol, = [i for i, e in enumerate(entries) if e.startswith('file /a50/m64/prepare_policy.sh ')]
snap = out / 'payload' / 'prepare_policy.sh'
snap.write_bytes((repo / 'tools/m11/prepare_policy.sh').read_bytes())
subprocess.run(['sh', '-n', str(snap)], check=True)
f = entries[pol].split(' ')
f[2] = str(snap)
entries[pol] = ' '.join(f)
(out / 'initramfs.list').write_text('\n'.join(entries) + '\n')
for p in sorted(out.rglob('*')):
    if p.is_file():
        print(hashlib.sha256(p.read_bytes()).hexdigest()[:16], p.relative_to(repo))
