#!/usr/bin/env python3
"""M11.4 I9: the I8 runtime (tools/m11/make_i8_runtime.py) plus a runtime mask for bluebinder.service.

M11.4 replaces the M5 built-in command-line mask (`CONFIG_CMDLINE ... systemd.mask=bluebinder.service`) with a
non-command-line clean disable (ADR-0008: bluebinder stays inactive and does not crash-loop). The init script creates
`${rootmnt}/run/systemd/system/bluebinder.service -> /dev/null`, the same transient mask object that
`systemctl mask --runtime` creates, before the switch_root handoff. Writes src/m11/i9-runtime/ and
reference/m11-modem/i9-init-delta.patch (delta against the I8 init).
"""
from pathlib import Path
import difflib, hashlib, subprocess, sys

repo = Path(__file__).resolve().parents[2]
subprocess.run([sys.executable, '-I', str(repo / 'tools/m11/make_i8_runtime.py')], check=True, stdout=subprocess.DEVNULL)
base = repo / 'src/m11/i7-runtime'  # the I8 init file is unchanged from I7
out = repo / 'src/m11/i9-runtime'
(out / 'payload').mkdir(parents=True, exist_ok=True)
entries = (repo / 'src/m11/i8-runtime/initramfs.list').read_text().splitlines()
base_init = base / 'halium-init-runtime'
init_entry, = [e for e in entries if e.startswith('file /init ')]
assert init_entry.split()[2] == str(base_init), init_entry
original = base_init.read_text()
handoff = 'exec busybox switch_root ${rootmnt} ${init} "$@" </dev/null >/dev/kmsg 2>&1'
assert original.count(handoff) == 1 and 'bluebinder' not in original
insertion = r'''# M11.4 I9 (ADR-0008): bluebinder.service is disabled by a runtime mask instead of a built-in command-line mask.
# `systemctl mask --runtime` creates exactly this link; the M5 `systemd.mask=bluebinder.service` word is gone.
busybox ln -sf /dev/null "${rootmnt}/run/systemd/system/bluebinder.service"
'''
updated = original.replace(handoff, insertion + handoff)
(out / 'halium-init-runtime').write_text(updated)
subprocess.run(['sh', '-n', str(out / 'halium-init-runtime')], check=True)
entries[entries.index(init_entry)] = init_entry.replace(str(base_init), str(out / 'halium-init-runtime'), 1)
(out / 'initramfs.list').write_text('\n'.join(entries) + '\n')
(repo / 'reference/m11-modem/i9-init-delta.patch').write_text(''.join(difflib.unified_diff(
    original.splitlines(True), updated.splitlines(True),
    fromfile='halium-init-runtime (I8)', tofile='halium-init-runtime (I9)')))
for p in sorted(out.rglob('*')):
    if p.is_file():
        print(hashlib.sha256(p.read_bytes()).hexdigest()[:16], p.relative_to(repo))
