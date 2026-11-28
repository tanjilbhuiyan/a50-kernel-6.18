#!/usr/bin/env python3
"""M10.4 I6: the I5 runtime (tools/m94/make_i5_runtime.py) without the ADR-0005 PulseAudio overlay hook.

ADR-0005 deferred the Android audio HAL until the M10 drivers existed; M10.4 C5 showed PulseAudio running on
module-droid-discover with the ported drivers (owner heard paplay). This removes only the ADR-0005 block (overlay of
/etc/pulse/touch.pa, a50-defer-audio.service, the user@32011 drop-in) and its two payload files; it keeps the
"mkdir /run/a50-m75" the ADR-0006 gst-hybris hook still needs. Writes src/m10/i6-runtime/{halium-init-runtime,
initramfs.list} and reference/m10-audio/i6-init-delta.patch (delta against the I5 init).
"""
from pathlib import Path
import difflib, hashlib, subprocess, sys

repo = Path(__file__).resolve().parents[2]
subprocess.run([sys.executable, '-I', str(repo / 'tools/m94/make_i5_runtime.py')], check=True, stdout=subprocess.DEVNULL)
base = repo / 'src/m94/i5-runtime'
out = repo / 'src/m10/i6-runtime'
out.mkdir(parents=True, exist_ok=True)
original = (base / 'halium-init-runtime').read_text()
start = '# M7.5 I2 (ADR-0005): runtime-only PulseAudio overlay without the unported Android audio HAL module.\n'
end = '# M7.5 I4 (ADR-0006):'
assert original.count(start) == 1 and original.count(end) == 1
a = original.index(start); b = original.index(end)
block = original[a:b]
assert 'defer_audio.sh' in block and '90-a50-audio.conf' in block and 'ADR-0006' not in block
replacement = ('# M10.4 I6: ADR-0005 audio deferral retired (PulseAudio uses module-droid-discover with the ported drivers).\n'
               'mkdir -p "${rootmnt}/run/a50-m75"\n')
updated = original[:a] + replacement + original[b:]
assert 'defer_audio' not in updated and 'ADR-0006' in updated
(out / 'halium-init-runtime').write_text(updated)
subprocess.run(['sh', '-n', str(out / 'halium-init-runtime')], check=True)
entries = (base / 'initramfs.list').read_text().splitlines()
init_entry, = [e for e in entries if e.startswith('file /init ')]
entries[entries.index(init_entry)] = init_entry.replace(str(base / 'halium-init-runtime'), str(out / 'halium-init-runtime'), 1)
drop = [e for e in entries if e.startswith(('file /a50/m75/defer_audio.sh ', 'file /a50/m75/touch.pa '))]
assert len(drop) == 2, drop
entries = [e for e in entries if e not in drop]
(out / 'initramfs.list').write_text('\n'.join(entries) + '\n')
(repo / 'reference/m10-audio/i6-init-delta.patch').write_text(''.join(difflib.unified_diff(
    original.splitlines(True), updated.splitlines(True), fromfile='halium-init-runtime (I5)', tofile='halium-init-runtime (I6)')))
for p in sorted(out.rglob('*')):
    if p.is_file():
        print(hashlib.sha256(p.read_bytes()).hexdigest()[:16], p.relative_to(repo))
