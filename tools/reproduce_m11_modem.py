#!/usr/bin/env python3
"""Build the experimental M11 modem stack (Shannon CP IPC, modem_v1, RIL, ABOX VSS, I9 runtime) from pinned public inputs.

Reuses the stable public build implementation with this profile's lock and output directory. The only addition is the
runtime file substitution: the M11 device policy (`tools/m11/prepare_policy.sh`, M6.4 policy plus read+mknod of the
audited radio partition) replaces the M6.4 script at the same target path `/a50/m64/prepare_policy.sh`, exactly as the
phone-tested I9 runtime did. No private worktree, backup or phone is needed; it never flashes.
"""
import importlib.util
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main():
    spec = importlib.util.spec_from_file_location('a50_m11_public_builder', ROOT / 'tools/reproduce_m8.py')
    builder = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(builder)
    builder.SNAPSHOT = ROOT / 'reproduce/m11-modem'
    builder.LOCK = json.loads((builder.SNAPSHOT / 'sources.lock.json').read_text())
    original = builder.prepare_runtime
    replacement = 'file /a50/m64/prepare_policy.sh %s 0644 0 0' % (ROOT / 'tools/m11/prepare_policy.sh')

    def prepare_runtime(work, assets):
        listing = original(work, assets)
        entries = listing.read_text().splitlines()
        matches = [i for i, e in enumerate(entries) if e.startswith('file /a50/m64/prepare_policy.sh ')]
        if len(matches) != 1:
            raise RuntimeError('expected one prepare_policy.sh entry in the base runtime, found %d' % len(matches))
        entries[matches[0]] = replacement
        listing.write_text('\n'.join(entries) + '\n')
        return listing

    builder.prepare_runtime = prepare_runtime
    builder.__doc__ = __doc__
    if not any(a == '--work' or a.startswith('--work=') for a in sys.argv[1:]):
        sys.argv.extend(('--work', str(ROOT / 'src/reproduce-m11-modem')))
    builder.main()


if __name__ == '__main__':
    main()
