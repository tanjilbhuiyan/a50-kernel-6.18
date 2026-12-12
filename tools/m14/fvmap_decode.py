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

CORES = {  # name: (power coefficient, capacity mips, phone max kHz, FVMap domain max kHz)
    'A53': (450, 230, 1742000, 2054000),
    'A73': (870, 480, 2314000, 2704000),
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


def identify(groups, domain_max):
    for idx, table in groups.items():
        if max(r for r, _ in table) == domain_max:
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
    for name, (coef, mips, maxf, domain_max) in CORES.items():
        idx, table = identify(groups, domain_max)
        if idx is None:
            print(f'# {name}: no FVMap domain with max {domain_max} kHz', file=sys.stderr)
            ok = False
            continue
        print(f'\n# {name}: FVMap idx {idx}, coefficient {coef}, mips {mips}, phone max {maxf} kHz '
              f'(domain max {domain_max})')
        print(f'# {"rate_khz":>9} {"volt_uv":>8} {"v_mV":>6} {"cap":>5} {"power(ems)":>10} {"uW":>9}  enabled')
        for rate, volt in sorted(table):
            f_mhz = rate / 1000
            v_mv = volt / 1000
            # stock: cap = f * mips * 1024 / fastest_domain_max_f / fastest_domain_mips (A73 480 @ 2314 MHz)
            cap = f_mhz * mips * 1024 / (2314000 / 1000) / 480
            power = coef * f_mhz * v_mv * v_mv / 1e9
            print(f'  {rate:9d} {volt:8d} {v_mv:6.1f} {cap:5.0f} {power:10.3f} {power * 1000:9.0f}  '
                  f'{"yes" if rate <= maxf else "no"}')
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main())
