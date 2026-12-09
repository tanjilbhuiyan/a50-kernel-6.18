#!/usr/bin/env python3
"""Build the m142e profile with schedutil as its default governor."""
import json
import os
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
SEED_OUT = ROOT / 'src/m10/m142e-out'
GOVERNOR = {
    'CONFIG_CPU_FREQ_DEFAULT_GOV_USERSPACE': 'n',
    'CONFIG_CPU_FREQ_DEFAULT_GOV_SCHEDUTIL': 'y',
    'CONFIG_CPU_FREQ_GOV_SCHEDUTIL': 'y',
    'CONFIG_CPU_FREQ_GOV_PERFORMANCE': 'y',
    'CONFIG_CPU_FREQ_GOV_ATTR_SET': 'y',
}


def verify_build(tag):
    report = ROOT / f'reference/m10-audio/{tag}-build-results.json'
    data = json.loads(report.read_text())
    delta = data.pop('config_delta_from_M9E2')
    # The new governor exposes this option, which stays disabled.
    if set(delta) != GOVERNOR.keys() | {'CONFIG_UCLAMP_TASK'} or delta['CONFIG_UCLAMP_TASK'] != [None, 'n']:
        raise RuntimeError(f'unexpected config delta from m142e: {delta}')
    out = ROOT / f'src/m10/{tag}-out'
    for name in ('arch/arm64/boot/dts/exynos/exynos9610-a50-gpu.dtb', 'usr/initramfs_data.cpio'):
        if (out / name).read_bytes() != (SEED_OUT / name).read_bytes():
            raise RuntimeError(f'{name} differs from m142e')
    if (ROOT / f'src/m10/dt-{tag}.img').read_bytes() != (ROOT / 'src/m10/dt-m142e.img').read_bytes():
        raise RuntimeError('packaged DT differs from m142e')
    data['config_delta_from_m142e'] = delta
    output = ROOT / f'reference/m12-power/{tag}-build-results.json'
    output.write_text(json.dumps(data, indent=2) + '\n')
    report.unlink()


def main():
    if len(sys.argv) == 1:
        sys.argv.append('m142h')
    if len(sys.argv) != 2:
        raise SystemExit('usage: build_m142h.py [TAG]')
    os.environ.setdefault('A50_KERNEL', 'src/m14/cpufreq-kernel')
    os.environ.setdefault('A50_BRANCH', 'a50-m14-cpufreq')
    os.environ.pop('A50_RUNTIME_LIST', None)
    sys.path.insert(0, str(ROOT / 'tools/m10'))
    import build_a1

    build_a1.SEED = SEED_OUT / '.config'
    build_a1.SEED_CPIO = SEED_OUT / 'usr/initramfs_data.cpio'
    build_a1.AUDIO = GOVERNOR
    build_a1.main()
    verify_build(sys.argv[1])


if __name__ == '__main__':
    main()
