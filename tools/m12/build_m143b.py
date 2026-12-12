#!/usr/bin/env python3
"""Build the m143a GPU devfreq boot (M14.2 config + MALI_DEVFREQ + GPU OPP table on ACPM G3D)."""
import json
import os
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
COOLING = {
    'CONFIG_CPU_THERMAL': 'y',
    'CONFIG_CPU_FREQ_THERMAL': 'y',
    'CONFIG_SCHED_HW_PRESSURE': 'y',
    'CONFIG_THERMAL_EMULATION': 'y',
    'CONFIG_ENERGY_MODEL': 'y',   # M14.2: EM from the FVP-derived opp-microwatt/opp-microvolt
    'CONFIG_THERMAL_GOV_POWER_ALLOCATOR': 'y',
    'CONFIG_MALI_DEVFREQ': 'y',   # M14.3: GPU devfreq on the FVMap G3D table
    'CONFIG_MALI_MIDGARD_DVFS': 'n',   # legacy DVFS (mutually exclusive, dependency of MALI_DEVFREQ)
    'CONFIG_THERMAL_DEFAULT_GOV_POWER_ALLOCATOR': 'n',   # default stays step_wise; BIG switches at runtime
}


def main():
    if len(sys.argv) == 1:
        sys.argv.append('m143b')
    if len(sys.argv) != 2:
        raise SystemExit('usage: build_m142i.py [TAG]')
    tag = sys.argv[1]
    os.environ.setdefault('A50_KERNEL', 'src/m14/cpufreq-kernel')
    os.environ.setdefault('A50_BRANCH', 'a50-m14-em')
    os.environ.pop('A50_RUNTIME_LIST', None)
    sys.path.insert(0, str(ROOT / 'tools/m10'))
    import build_a1

    build_a1.SEED = ROOT / 'src/m10/m142h-out/.config'
    build_a1.SEED_CPIO = ROOT / 'src/m10/m142h-out/usr/initramfs_data.cpio'
    build_a1.AUDIO = COOLING
    build_a1.main()

    report = ROOT / f'reference/m10-audio/{tag}-build-results.json'
    data = json.loads(report.read_text())
    delta = data.pop('config_delta_from_M9E2')
    if set(delta) != COOLING.keys():
        raise RuntimeError(f'unexpected config delta from m142h: {delta}')
    data['config_delta_from_m142h'] = delta
    (ROOT / f'reference/m12-power/{tag}-build-results.json').write_text(json.dumps(data, indent=2) + '\n')
    report.unlink()


if __name__ == '__main__':
    main()
