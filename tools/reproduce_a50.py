#!/usr/bin/env python3
"""Build the current A50 kernel (reproduce/current, see its README) from pinned public inputs. No phone access.

With --stock-dt and --stock-dtbo (8 MiB partition images from your own stock firmware) it also packs the two
device-tree partition images; without them it stops at boot.img and the raw DTB.
"""
import importlib.util
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SNAPSHOT = ROOT / 'reproduce/current'


def option(name):
    """Take our own option out of sys.argv; the shared builder parses the rest."""
    if name not in sys.argv:
        return None
    i = sys.argv.index(name)
    if i + 1 == len(sys.argv):
        raise SystemExit(f'{name} needs a file')
    value = Path(sys.argv[i + 1]).resolve()
    del sys.argv[i:i + 2]
    return value


def main():
    if {'-h', '--help'} & set(sys.argv):
        print('own options: --stock-dt DT.img --stock-dtbo DTBO.img (both or none)\n')
    stock = {'dt.img': option('--stock-dt'), 'dtbo.img': option('--stock-dtbo')}
    if len([p for p in stock.values() if p]) == 1:
        raise SystemExit('give both --stock-dt and --stock-dtbo, or none')
    spec = importlib.util.spec_from_file_location('a50_builder', ROOT / 'tools/reproduce_m8.py')
    builder = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(builder)
    lock = builder.LOCK = json.loads((SNAPSHOT / 'sources.lock.json').read_text())
    run, verify = builder.run, builder.verify
    if stock['dt.img']:
        for name, path in stock.items():
            verify(path, lock['stock_images'][name])
    builder.bootstrap.LOCK['assets'].update({n: {k: f[k] for k in ('url', 'sha256')} for n, f in lock['firmware'].items()})
    base_runtime, base_build = builder.prepare_runtime, builder.build

    def prepare_runtime(work, assets):
        listing = base_runtime(work, assets)
        content = listing.read_text().splitlines()
        for target, source in lock['runtime_replace'].items():  # newer versions of files the base start-up has
            prefix = f'file {target} '
            matches = [i for i, line in enumerate(content) if line.startswith(prefix)]
            if len(matches) != 1:
                raise RuntimeError(f'expected one entry for {target} in the initramfs')
            content[matches[0]] = f'{prefix}{ROOT / source} 0644 0 0'
        listing.write_text('\n'.join(content) + '\n')
        # Firmware that Samsung's own 4.14 kernel builds in, converted from its public source.
        firmware = work / 'firmware'
        for name, info in lock['firmware'].items():
            target = firmware / info['output']
            target.parent.mkdir(parents=True, exist_ok=True)
            run('python3', '-I', ROOT / 'tools/m14/ihex2bin.py', assets / name, target)
            verify(target, info['output_sha256'])
        rendered = work / 'snapshot'
        rendered.mkdir(exist_ok=True)
        (rendered / 'config').write_text((SNAPSHOT / 'config').read_text().replace('@FIRMWARE@', str(firmware)))
        builder.SNAPSHOT = rendered
        return listing

    def build(work, listing, jobs):
        base_build(work, listing, jobs)
        if not stock['dt.img']:
            print('No stock images given: dt.img and dtbo.img were not packed.')
            return
        noop = work / 'dtbo-noop.dtbo'
        run(work / 'out/scripts/dtc/dtc', '-q', '-@', '-I', 'dts', '-O', 'dtb', '-o', noop,
            ROOT / 'reference/dt-6.18/dtbo-a50-rev6-noop.dts')
        dtb = work / 'out/arch/arm64/boot/dts/exynos/exynos9610-a50-gpu.dtb'
        for name, entry in (('dt.img', f'0={dtb}'), ('dtbo.img', f'5={noop}')):
            run('python3', '-I', ROOT / 'tools/dt_table.py', 'build', stock[name], work / name, '--set', entry)
            verify(work / name, lock['expected'][name])
            print(f'{work / name}: identical to the image tested on the phone')

    builder.prepare_runtime, builder.build = prepare_runtime, build
    builder.__doc__ = __doc__
    if not any(arg == '--work' or arg.startswith('--work=') for arg in sys.argv[1:]):
        sys.argv.extend(('--work', str(ROOT / 'src/reproduce-current')))
    try:
        builder.main()
    except subprocess.CalledProcessError as error:
        raise SystemExit(f'build step failed: {error}')


if __name__ == '__main__':
    main()
