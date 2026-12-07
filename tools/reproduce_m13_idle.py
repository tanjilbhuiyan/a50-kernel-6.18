#!/usr/bin/env python3
"""Build the A50 M13.5 deep-idle interim profile from pinned inputs."""
import importlib.util
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main():
    spec = importlib.util.spec_from_file_location('a50_idle_builder', ROOT / 'tools/reproduce_m8.py')
    builder = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(builder)
    builder.SNAPSHOT = ROOT / 'reproduce/m13-idle'
    builder.LOCK = json.loads((builder.SNAPSHOT / 'sources.lock.json').read_text())
    base_runtime = builder.prepare_runtime

    def prepare_runtime(work, assets):
        listing = base_runtime(work, assets)
        prefix = 'file /a50/m64/prepare_policy.sh '
        content = listing.read_text().splitlines()
        matches = [i for i, line in enumerate(content) if line.startswith(prefix)]
        if len(matches) != 1:
            raise RuntimeError('expected one device policy entry in the I10 initramfs')
        content[matches[0]] = f'{prefix}{ROOT / "tools/m11/prepare_policy.sh"} 0644 0 0'
        listing.write_text('\n'.join(content) + '\n')
        return listing

    builder.prepare_runtime = prepare_runtime
    builder.__doc__ = __doc__
    if not any(arg == '--work' or arg.startswith('--work=') for arg in sys.argv[1:]):
        sys.argv.extend(('--work', str(ROOT / 'src/reproduce-m13-idle')))
    builder.main()


if __name__ == '__main__':
    main()
