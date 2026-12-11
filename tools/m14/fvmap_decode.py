#!/usr/bin/env python3
"""Decode the A50FVMAP kernel log lines (A50FVMAP idx=N lv=I rate_khz=R volt_uv=V) into CPU tables and the
Samsung energy-model numbers, then print a DT-ready OPP/EM table.

Model (stock kernel/sched/ems/energy_table.c, CONFIG_SIMPLIFIED_ENERGY_MODEL):
    power   = coefficient * f[MHz] * v[mV]^2 / 1e9      (coefficient: 450 A53, 870 A73)
    cap     = f * mips * 1024 / max_f / max_mips         (mips: 230 A53, 480 A73)
These are the stock energy *comparison* units. For mainline `opp-microwatt` the same expression is scaled to
microwatts (x1000) and the script prints both, so the units can be checked against the ECT matrix.
"""

import re
import sys
from pathlib import Path

CORES = {  # name: (power coefficient, capacity mips, max frequency kHz, dt phandles used by this port)
    'A53': (450, 230, 1742000),
    'A73': (870, 480, 2314000),
}
LINE = re.compile(r'A50FVMAP idx=(\d+) lv=(\d+) rate_khz=(\d+) volt_uv=(\d+)')
BASE = re.compile(r'A50FVMAP base=(0x[0-9a-fA-F]+)')


def parse(path):
    groups = {}
    base = None
    for line in Path(path).read_text(errors='replace').splitlines():
        m = BASE.search(line)
        if m:
            base = m.group(1)
        m = LINE.search(line)
        if m:
            idx, lv, rate, volt = map(int, m.groups())
            groups.setdefault(idx, {})[lv] = (rate, volt)
    return base, {i: [v[k] for k in sorted(v)] for i, v in groups.items()}


def identify(groups, rates):
    want = sorted(rates)
    for idx, table in groups.items():
        if sorted(r for r, _ in table) == want:
            return idx, table
    return None, None


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else 'reference/m14-dvfs/fvmap-dump.txt'
    base, groups = parse(path)
    print(f'# FVMap base {base}, {len(groups)} non-empty domains')
    for idx in sorted(groups):
        rates = [r for r, _ in groups[idx]]
        print(f'#   idx {idx:2d}: {len(rates):2d} levels, {min(rates)}..{max(rates)} kHz')
    ok = True
    for name, (coef, mips, maxf) in CORES.items():
        rates = [403000, 598000, 702000, 806000, 910000, 1053000, 1118000, 1222000,
                 1326000, 1456000, 1534000, 1638000, 1742000] if name == 'A53' else \
                [936000, 1040000, 1144000, 1248000, 1352000, 1456000, 1508000, 1664000,
                 1768000, 1898000, 1976000, 2080000, 2184000, 2210000, 2314000]
        idx, table = identify(groups, rates)
        if idx is None:
            print(f'# {name}: no FVMap domain matches the stock level list', file=sys.stderr)
            ok = False
            continue
        print(f'\n# {name}: FVMap idx {idx}, coefficient {coef}, mips {mips}, max {maxf} kHz')
        print(f'# {"rate_khz":>9} {"volt_uv":>8} {"v_mV":>6} {"cap":>5} {"power(ems)":>10} {"uW":>9}')
        for rate, volt in sorted(table):
            f_mhz = rate / 1000
            v_mv = volt / 1000
            cap = f_mhz * mips * 1024 / (maxf / 1000) / mips
            power = coef * f_mhz * v_mv * v_mv / 1e9
            print(f'  {rate:9d} {volt:8d} {v_mv:6.1f} {cap:5.0f} {power:10.3f} {power * 1000:9.0f}')
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main())
