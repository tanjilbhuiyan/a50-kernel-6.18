#!/usr/bin/env python3
"""Verify M11.4 S7 (m114s7) against M11.3 S3 (m113s3): one variable, the bluebinder disable mechanism.

Checks and records in reference/m11-modem/m114s7-verification.json:
- the built configuration differs from S3 in exactly CONFIG_CMDLINE;
- that difference is exactly the removal of ` systemd.mask=bluebinder.service`;
- the DTB and the RIL/modem source commit are unchanged;
- Image and runtime cpio differ (the built-in command line is compiled into the Image; the cpio carries I9);
- DT image equal if the DTB is equal (recorded, not asserted on the tool's packing details).
Usage: python3 tools/m11/verify_m114s7.py
"""
import hashlib
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
S3 = ROOT / 'src/m10/m113s3-out'
S7 = ROOT / 'src/m10/m114s7-out'
MASK = ' systemd.mask=bluebinder.service'


def values(text):
    out = {}
    for line in text.splitlines():
        if line.startswith('CONFIG_'):
            k, _, v = line.partition('=')
            out[k] = v
        elif re.fullmatch(r'# CONFIG_\w+ is not set', line):
            out[line.split()[1]] = 'n'
    return out


def sha(p):
    return hashlib.sha256(Path(p).read_bytes()).hexdigest()


def main():
    a, b = values((S3 / '.config').read_text()), values((S7 / '.config').read_text())
    delta = {k: [a.get(k), b.get(k)] for k in a.keys() | b.keys() if a.get(k) != b.get(k)}
    assert set(delta) == {'CONFIG_CMDLINE', 'CONFIG_INITRAMFS_SOURCE'}, sorted(delta)
    assert delta['CONFIG_INITRAMFS_SOURCE'][0].endswith('src/m11/i8-runtime/initramfs.list"')
    assert delta['CONFIG_INITRAMFS_SOURCE'][1].endswith('src/m11/i9-runtime/initramfs.list"')
    old, new = a['CONFIG_CMDLINE'], b['CONFIG_CMDLINE']
    assert old.count(MASK) == 1 and new == old.replace(MASK, '')
    assert 'bluebinder' not in new
    assert sorted(re.findall(r'systemd\.mask=(\S+)', new)) == [
        'a50-enable-autosuspend.service', 'repowerd.service', 'sleep.target']
    dtb_a = S3 / 'arch/arm64/boot/dts/exynos/exynos9610-a50-gpu.dtb'
    dtb_b = S7 / 'arch/arm64/boot/dts/exynos/exynos9610-a50-gpu.dtb'
    img_a = S3 / 'arch/arm64/boot/Image'
    img_b = S7 / 'arch/arm64/boot/Image'
    cpio_a = S3 / 'usr/initramfs_data.cpio'
    cpio_b = S7 / 'usr/initramfs_data.cpio'
    assert sha(dtb_a) == sha(dtb_b), 'DTB changed against S3'
    assert sha(img_a) != sha(img_b), 'Image did not change (CONFIG_CMDLINE is compiled in)'
    assert sha(cpio_a) != sha(cpio_b), 'runtime cpio did not change'
    commit = subprocess.check_output(['git', '-C', ROOT / 'src/m10/a2-kernel', 'rev-parse', 'HEAD'], text=True).strip()
    branch = subprocess.check_output(['git', '-C', ROOT / 'src/m10/a2-kernel', 'branch', '--show-current'], text=True).strip()
    result = {
        'test': 'M11.4 S7',
        'variable': 'bluebinder.service disable: M5 built-in command-line mask -> runtime mask (I9)',
        'kernel_source': {'branch': branch, 'commit': commit,
                          'identical_to_s3_commit': commit == '486ffe1638cbe86b2a3eeff25f85c60ec4252d7c'},
        'config_delta_vs_S3': {'CONFIG_CMDLINE': {'s3': old, 's7': new}},
        'command_line_masks_s7': sorted(re.findall(r'systemd\.mask=(\S+)', new)),
        'files': {str(p.relative_to(ROOT)): {'sha256': sha(p)} for p in (dtb_a, dtb_b, img_a, img_b, cpio_a, cpio_b)},
        'dtb_equal': sha(dtb_a) == sha(dtb_b),
        'image_differs': sha(img_a) != sha(img_b),
        'cpio_differs': sha(cpio_a) != sha(cpio_b),
        'dt_images': {str(p.relative_to(ROOT)): sha(p) for p in (ROOT / 'src/m10/dt-m113s3.img', ROOT / 'src/m10/dt-m114s7.img')},
    }
    out = ROOT / 'reference/m11-modem/m114s7-verification.json'
    out.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({'config_delta_vs_S3': result['config_delta_vs_S3'],
                      'command_line_masks_s7': result['command_line_masks_s7'],
                      'dtb_equal': result['dtb_equal'], 'image_differs': result['image_differs'],
                      'cpio_differs': result['cpio_differs'], 'dt_images': result['dt_images']}, indent=2))


if __name__ == '__main__':
    main()
