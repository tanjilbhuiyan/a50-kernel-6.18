#!/bin/sh
# ADR-0011: give the Android container's modem daemons (cbd, rild) a RAM copy of their EFS files.
# Transient read-only mount (ro,noload,nodev,nosuid,noexec) of the audited EFS partition at a private /run path, copy
# only the nine radio-owned modem files (owner/mode kept; ADR-0011, ADR-0012) into a private size-limited tmpfs mounted at the container's
# /mnt/vendor/efs, unmount EFS at once. EFS is never written. Logs names/counts only, never contents.
# Runs after mount-android-partitions (the container rootfs exists) and before the container starts.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
M=/run/a50-efs-modem
T=/var/lib/lxc/android/rootfs/mnt/vendor/efs
FILES="nv_data.bin nv_data.bin.md5 nv.log mps_code.dat factory.prop telephony.prop .nv_data.bak .nv_data.bak.md5 .nv_state"
# cbd validates the CP's NV data against these two before the CP can run (ADR-0011): without both, no RAM copy at all.
MANDATORY="nv_data.bin nv_data.bin.md5"
log() { echo "a50-modem-efs: $*" > /dev/kmsg 2>/dev/null; echo "a50-modem-efs: $*"; }
refuse() { log "REFUSE: $*"; exit 0; }
# Review M11-R1: every cleanup is checked. A failed EFS unmount is reported as such (EFS stays read-only) and the unit
# fails (exit 1) instead of logging success.
efs_off() {
    if umount "$M"; then rmdir "$M" 2>/dev/null; return 0; fi
    log "ERROR: EFS unmount FAILED; it stays mounted read-only at $M"; return 1
}

case "$(uname -r)" in 6.18*) ;; *) refuse "not a 6.18 kernel";; esac
. /usr/lib/lxc-android-config/common.sh 2>/dev/null
dev=$(find_partition_path efs 2>/dev/null)
[ "$(readlink -f "$dev")" = /dev/sda3 ] || refuse "efs partition is not the audited /dev/sda3"
grep -q '^/dev/sda3 ' /proc/mounts && refuse "efs already mounted elsewhere"
mountpoint -q /var/lib/lxc/android/rootfs || refuse "container rootfs not mounted"
[ "$(timeout 3 lxc-info -n android -s -H 2>/dev/null)" = RUNNING ] && refuse "Android already running"
mkdir -p "$T" || refuse "cannot create $T"
mountpoint -q "$T" && refuse "$T already a mount point"
mkdir -p "$M" && chmod 0700 "$M"
mountpoint -q "$M" && refuse "$M already a mount point"
mount -t ext4 -o ro,noload,nodev,nosuid,noexec /dev/sda3 "$M" || refuse "read-only mount failed"
case ",$(findmnt -n -o OPTIONS -M "$M")," in
    *,ro,*) ;;
    *) efs_off || exit 1; refuse "mount is not read-only (unmounted)";;
esac
total=0
for f in $FILES; do [ -f "$M/$f" ] && total=$((total + $(stat -c %s "$M/$f"))); done
if [ "$total" -gt 4194304 ]; then efs_off || exit 1; refuse "modem files larger than 4 MiB ($total bytes)"; fi
# Stock: /mnt/vendor/efs is 0771 radio(1001):system(1000).
if ! mount -t tmpfs -o mode=0771,uid=1001,gid=1000,size=4m,nosuid,nodev,noexec a50-modem-efs "$T"; then
    efs_off || exit 1; refuse "tmpfs mount failed"
fi
n=0; missing=""; failed=""
for f in $FILES; do
    if [ ! -f "$M/$f" ]; then missing="$missing $f"
    elif cp -p "$M/$f" "$T/$f"; then n=$((n + 1))
    else failed="$failed $f"; rm -f "$T/$f"
    fi
done
efs_off; efs_rc=$?
bad=""
for f in $MANDATORY; do [ -f "$T/$f" ] || bad="$bad $f"; done
if [ -n "$bad" ]; then
    # An incomplete snapshot is worse than none: cbd would validate or "restore" against partial NV data.
    umount "$T" || log "ERROR: could not discard the incomplete RAM copy at $T"
    log "REFUSE: mandatory modem files not in RAM:$bad${failed:+ (copy failed:$failed)}; RAM copy discarded"
    exit "$efs_rc"
fi
log "efs mounted read-only, $n modem files copied to RAM ($total bytes)$([ "$efs_rc" = 0 ] && echo ", unmounted")${missing:+; missing:$missing}${failed:+; copy FAILED:$failed}"
exit "$efs_rc"
