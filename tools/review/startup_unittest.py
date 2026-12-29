#!/usr/bin/env python3
"""The two start scripts of the ramdisk when a step fails (reviews M6-R1, M11-R1). Host only: commands are stand-ins, paths lie in a
temporary directory, the "mounts" are lines of a text file. startup_unittest.py [EFS_SCRIPT MOUNT_SCRIPT]"""
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
EFS, MNT = (Path(a) for a in sys.argv[1:3]) if len(sys.argv) > 2 else (ROOT / "tools/m11/efs_modem_copy.sh", ROOT / "tools/m64/mount_android_safe.sh")
STUBS = r'''
N=0
mount() { N=$((N + 1)); [ "$N" = "${FAIL_MOUNT:-0}" ] && return 32; for t; do :; done; echo "$t" >> "$W/mounts"; [ "$t" != "${M:-}" ] || cp "$W/efs/"* "$W/efs/".n* "$M/" 2>/dev/null; return 0; }
umount() { for t; do :; done; [ "$t" = "${FAIL_UMOUNT:-none}" ] && return 32; mountpoint -q "$t" || return 32; grep -vxF "$t" "$W/mounts" > "$W/m2"; mv "$W/m2" "$W/mounts"; case "$t" in *vendor/efs|*a50-efs-modem) rm -rf "$t"; mkdir -p "$t";; esac; }
mountpoint() { for t; do :; done; grep -qxF "$t" "$W/mounts"; }
findmnt() { case "$*" in *OPTIONS*userdata*) echo rw;; *OPTIONS*) echo ro;; *FSTYPE*) echo ext4;; *FSROOT*) echo /;; *"TARGET $W"*) echo x;; *) echo 8:1;; esac; }
uname() { echo 6.18.70; }
find_partition_path() { echo "/dev/$1"; }
readlink() { case "$*" in *efs*) echo /dev/sda3;; *) echo /dev/sda26;; esac; }
grep_() { command grep "$@"; }
lxc-info() { echo STOPPED; }
timeout() { shift; echo STOPPED; }
cp() { case "$*" in "-p "*"/${FAIL_CP:-none} "*) return 1;; esac; command cp "$@"; }
'''


def run(script, before, **env):
    with tempfile.TemporaryDirectory() as t:
        w = Path(t)
        for d in ("android/vendor", "android/data", "android/cache", "android/mnt", "dev/binderfs", "run", "userdata", "var/lib/android-data",
                  "var/lib/lxc/android/rootfs/mnt/vendor/efs", "efs"):
            (w / d).mkdir(parents=True)
        for f in ("binder", "hwbinder", "vndbinder", "anbox-binder", "anbox-hwbinder", "anbox-vndbinder"):
            (w / "dev/binderfs" / f).touch()
        for f in "nv_data.bin nv_data.bin.md5 nv.log mps_code.dat factory.prop telephony.prop .nv_data.bak .nv_data.bak.md5 .nv_state".split():
            (w / "efs" / f).write_text(f)
        s = script.read_text()
        for a in ("/run/a50", "/var/lib", "/android ", "/android/", "/dev/binderfs", "/dev/$name", "/dev/__", "/dev/socket", "/userdata"):
            s = s.replace(a, f"{w}{a}")
        s = s.replace(f"{w}/var/lib/lxc{w}/android/", f"{w}/var/lib/lxc/android/").replace("rootfs/mnt", "rootfs/mnt")
        s = s.replace(". /usr/lib/lxc-android-config/common.sh", ":").replace("/dev/kmsg", "/dev/null").replace("[ -b ", "[ -n ").replace("[ -c ", "[ -n ")
        s = s.replace("grep -q '^/dev/sda3 ' /proc/mounts", "false")
        head, body = s.split("\n", 1)
        (w / "mounts").write_text("".join(f"{w}{m}\n" for m in before))
        (w / "s.sh").write_text(f"{head}\nW={w}\n{STUBS}\n{body}")
        r = subprocess.run(["bash", w / "s.sh"], capture_output=True, text=True, env={"PATH": "/usr/bin:/bin", **{k: v.replace("@", str(w)) for k, v in env.items()}})
        after = [m.replace(str(w), "") for m in (w / "mounts").read_text().split()]
        copied = sorted(p.name for p in (w / "var/lib/lxc/android/rootfs/mnt/vendor/efs").iterdir())
        links = sorted(p.name for p in (w / "dev").iterdir() if p.is_symlink())
        return r.returncode, after, copied, links, (r.stdout + r.stderr).replace(str(w), "")


bad = 0


def check(name, ok, out):
    global bad
    bad += not ok
    print("PASS" if ok else "FAIL", name, "" if ok else "\n    " + out.strip().replace("\n", "\n    ")[-900:])


ROOTFS, RAM, E = "/var/lib/lxc/android/rootfs", "/var/lib/lxc/android/rootfs/mnt/vendor/efs", "/run/a50-efs-modem"
rc, m, c, _, o = run(EFS, [ROOTFS])
check("modem copy: all well, 9 files, EFS unmounted", rc == 0 and len(c) == 9 and m == [ROOTFS, RAM], o)
for f in ("nv_data.bin", "nv_data.bin.md5"):
    rc, m, c, _, o = run(EFS, [ROOTFS], FAIL_CP=f)
    check(f"modem copy: {f} not copied, no partial copy left", m == [ROOTFS] and not c, o)
rc, m, c, _, o = run(EFS, [ROOTFS], FAIL_CP="nv.log")
check("modem copy: a file of less weight fails, the rest stays and it is reported", rc == 0 and len(c) == 8 and "FAILED: nv.log" in o, o)
rc, m, c, _, o = run(EFS, [ROOTFS], FAIL_UMOUNT="@" + E)
check("modem copy: a failed EFS unmount is reported", rc != 0 and E in m and "unmount FAILED" in o, o)
rc, m, c, l, o = run(MNT, ["/android", ROOTFS])
full = m
check("Android mounts: all well", rc == 0 and m[-1] == ROOTFS and "/android/vendor" in m and len(l) >= 3, o)
for k in range(1, len(full) - 1 + 1):
    rc, m, c, l, o = run(MNT, ["/android", ROOTFS], FAIL_MOUNT=str(k))
    if rc == 0:
        break
    check(f"Android mounts: mount {k} fails, everything as before", sorted(m) == ["/android", ROOTFS] and not l, o + f"\nleft: {m} {l}")
sys.exit(bad and 1)
