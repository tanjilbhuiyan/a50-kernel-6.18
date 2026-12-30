#!/usr/bin/env python3
"""Refresh reproduce/current (config, sources.lock.json) from a finished image of the project's own builder.

Usage: python3 -I tools/refresh_current.py TAG DATE      (run tools/export_patches.sh first)
Then check with tools/reproduce_a50.py: it must rebuild the same source tree, start-up and device tree.
"""
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SNAPSHOT = ROOT / 'reproduce/current'
tag, date = sys.argv[1:]
sha = lambda path: hashlib.sha256(Path(path).read_bytes()).hexdigest()
out = ROOT / f'src/m10/{tag}-out'
git = lambda *a: subprocess.run(['git', '-C', str(ROOT / 'src/m17/lts-kernel'), *a], check=True, capture_output=True,
                                text=True).stdout.strip()

config = (out / '.config').read_text()
config, n = re.subn(r'(?m)^CONFIG_INITRAMFS_SOURCE=.*$', 'CONFIG_INITRAMFS_SOURCE="@INITRAMFS@"', config)
config, m = re.subn(r'(?m)^CONFIG_EXTRA_FIRMWARE_DIR=.*$', 'CONFIG_EXTRA_FIRMWARE_DIR="@FIRMWARE@"', config)
assert (n, m) == (1, 1) and '/home/' not in config
(SNAPSHOT / 'config').write_text(config)

lock = json.loads((SNAPSHOT / 'sources.lock.json').read_text())
version = git('show', 'HEAD:Makefile').split('\n', 5)
number = '.'.join(line.split('=')[1].strip() for line in version[1:4])
lock['profile'] = f'Galaxy A50, Linux {number} (image {tag}, {date})'
lock['clean_source_commit'] = git('rev-parse', 'HEAD')
lock['kernel_tree'] = git('rev-parse', 'HEAD^{tree}')
patches = sorted(str(p.relative_to(ROOT)) for p in (ROOT / 'patches').glob('[0-9]*.patch'))
lock['patches'] = patches
lock['tracked_inputs'] = {k: v for k, v in lock['tracked_inputs'].items() if not k.startswith('patches/')}
for path, old in lock['tracked_inputs'].items():
    new = sha(ROOT / path)
    if new != old:
        print('input changed:', path)
        lock['tracked_inputs'][path] = new
lock['tracked_inputs'].update({p: sha(ROOT / p) for p in patches})
expected = {'initramfs_data.cpio': out / 'usr/initramfs_data.cpio',
            'dtb': out / 'arch/arm64/boot/dts/exynos/exynos9610-a50-gpu.dtb', 'dt.img': ROOT / f'src/m10/dt-{tag}.img',
            'halium-init-runtime': ROOT / f'src/m12/{tag}-runtime/halium-init-runtime'}
for name, path in expected.items():
    if lock['expected'][name] != sha(path):
        print('result changed:', name)
    lock['expected'][name] = sha(path)
(SNAPSHOT / 'sources.lock.json').write_text(json.dumps(lock, indent=1) + '\n')
print(lock['profile'], len(patches), 'patches, tree', lock['kernel_tree'][:12], 'BOOT', sha(ROOT / f'src/m10/boot-{tag}.img')[:16])
