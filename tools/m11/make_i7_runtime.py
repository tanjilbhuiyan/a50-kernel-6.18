#!/usr/bin/env python3
"""M11.2 I7: the I6 runtime (tools/m10/make_i6_runtime.py) plus the ADR-0011 modem EFS RAM copy.

Inserts one block before the switch_root handoff that stages tools/m11/efs_modem_copy.sh in /run/a50-m11 and adds a
oneshot system unit ordered after mount-android-partitions and before lxc-android-config (pulled in by a drop-in), so
the container starts with a RAM copy of the six modem EFS files at /mnt/vendor/efs. Writes src/m11/i7-runtime/
{halium-init-runtime,initramfs.list,payload/*} and reference/m11-modem/i7-init-delta.patch (delta against the I6 init).
"""
from pathlib import Path
import difflib, hashlib, subprocess, sys

repo = Path(__file__).resolve().parents[2]
subprocess.run([sys.executable, '-I', str(repo / 'tools/m10/make_i6_runtime.py')], check=True, stdout=subprocess.DEVNULL)
base = repo / 'src/m10/i6-runtime'
out = repo / 'src/m11/i7-runtime'
(out / 'payload').mkdir(parents=True, exist_ok=True)
entries = (base / 'initramfs.list').read_text().splitlines()
init_entry, = [e for e in entries if e.startswith('file /init ')]
original = (base / 'halium-init-runtime').read_text()
handoff = 'exec busybox switch_root ${rootmnt} ${init} "$@" </dev/null >/dev/kmsg 2>&1'
assert original.count(handoff) == 1 and 'ADR-0011' not in original and 'ADR-0009' in original
insertion = r'''# M11.2 I7 (ADR-0011): RAM copy of the modem EFS files for cbd/rild, from a transient read-only EFS mount.
mkdir -p "${rootmnt}/run/a50-m11" "${rootmnt}/run/systemd/system/lxc-android-config.service.d"
busybox cp /a50/m11/efs_modem_copy.sh "${rootmnt}/run/a50-m11/"
cat > "${rootmnt}/run/systemd/system/a50-modem-efs.service" <<'A50M11_UNIT'
[Unit]
Description=A50 6.18: RAM copy of the modem EFS files from read-only EFS (ADR-0011)
DefaultDependencies=no
After=mount-android-partitions.service
Before=lxc-android-config.service
[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/sh /run/a50-m11/efs_modem_copy.sh
A50M11_UNIT
cat > "${rootmnt}/run/systemd/system/lxc-android-config.service.d/91-a50-modem-efs.conf" <<'A50M11_UNIT'
[Unit]
Wants=a50-modem-efs.service
After=a50-modem-efs.service
A50M11_UNIT
'''
updated = original.replace(handoff, insertion + handoff)
(out / 'halium-init-runtime').write_text(updated)
subprocess.run(['sh', '-n', str(out / 'halium-init-runtime')], check=True)
entries[entries.index(init_entry)] = init_entry.replace(str(base / 'halium-init-runtime'), str(out / 'halium-init-runtime'), 1)
snap = out / 'payload' / 'efs_modem_copy.sh'
snap.write_bytes((repo / 'tools/m11/efs_modem_copy.sh').read_bytes())
subprocess.run(['sh', '-n', str(snap)], check=True)
entries.append('dir /a50/m11 0755 0 0')
entries.append(f'file /a50/m11/efs_modem_copy.sh {snap} 0644 0 0')
(out / 'initramfs.list').write_text('\n'.join(entries) + '\n')
(repo / 'reference/m11-modem/i7-init-delta.patch').write_text(''.join(difflib.unified_diff(
    original.splitlines(True), updated.splitlines(True), fromfile='halium-init-runtime (I6)', tofile='halium-init-runtime (I7)')))
for p in sorted(out.rglob('*')):
    if p.is_file():
        print(hashlib.sha256(p.read_bytes()).hexdigest()[:16], p.relative_to(repo))
