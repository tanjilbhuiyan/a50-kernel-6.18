#!/bin/sh
# ADR-0009: pass the factory Wi-Fi MAC and Bluetooth address from EFS to the 6.18 SCSC drivers.
# Transient read-only mount (ro,noload,nodev,nosuid,noexec) of the audited EFS partition at a private /run path,
# read two 17-byte files, unmount immediately. Never writes to EFS. Logs outcome only, never the values.
# On any refusal the drivers keep their random fallback.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
M=/run/a50-efs
log() { echo "a50-efs-addresses: $*" > /dev/kmsg 2>/dev/null; echo "a50-efs-addresses: $*"; }
mac_ok() { echo "$1" | grep -q -E '^[0-9A-Fa-f]{2}(:[0-9A-Fa-f]{2}){5}$'; }
# Review M9-R1: each file reports absent / unreadable / read (values never logged); the unmount is checked.
readf() {   # readf FILE -> $val (value) and $state (absent | unreadable | read), in this shell
    val=
    if [ ! -e "$1" ]; then state=absent
    elif v=$(head -c 64 "$1" 2>/dev/null); then state=read; val=$(printf '%s' "$v" | tr -d '\r\n ')
    else state=unreadable
    fi
}
efs_off() {
    if umount "$M"; then rmdir "$M" 2>/dev/null; log "efs unmounted"; return 0; fi
    log "ERROR: EFS unmount FAILED; it stays mounted read-only at $M"; return 1
}

. /usr/lib/lxc-android-config/common.sh 2>/dev/null
dev=$(find_partition_path efs 2>/dev/null)
[ "$(readlink -f "$dev")" = /dev/sda3 ] || { log "REFUSE: efs partition is not the audited /dev/sda3"; exit 0; }
grep -q ' /dev/sda3 \|^/dev/sda3 ' /proc/mounts && { log "REFUSE: efs already mounted elsewhere"; exit 0; }
mkdir -p "$M" && chmod 0700 "$M"
mountpoint -q "$M" && { log "REFUSE: $M already a mount point"; exit 0; }
mount -t ext4 -o ro,noload,nodev,nosuid,noexec /dev/sda3 "$M" || { log "REFUSE: read-only mount failed"; exit 0; }
case ",$(findmnt -n -o OPTIONS -M "$M")," in
    *,ro,*) ;;
    *) efs_off; log "REFUSE: mount is not read-only"; exit 0;;
esac
readf "$M/wifi/.mac.info"; wifi=$val; wifi_state=$state
readf "$M/bluetooth/bt_addr"; bt=$val; bt_state=$state
log "efs mounted read-only; wifi file $wifi_state, bluetooth file $bt_state"
efs_off; efs_rc=$?

if [ "$wifi_state" != read ]; then
    log "wifi: factory file $wifi_state (driver keeps random fallback)"
elif ! mac_ok "$wifi"; then
    log "wifi: factory file malformed (driver keeps random fallback)"
elif [ ! -w /sys/wifi/mac_addr ]; then
    log "wifi: driver interface absent (driver keeps random fallback)"
else
    printf '%s' "$wifi" > /sys/wifi/mac_addr && log "wifi: factory MAC passed to driver" || log "wifi: write failed"
fi
P=/sys/module/scsc_bt/parameters/bluetooth_address
if [ "$bt_state" != read ]; then
    log "bluetooth: factory file $bt_state (driver keeps random fallback)"
elif ! mac_ok "$bt"; then
    log "bluetooth: factory file malformed (driver keeps random fallback)"
elif [ ! -w "$P" ]; then
    log "bluetooth: driver interface absent (driver keeps random fallback)"
else
    printf '0x%s' "$(echo "$bt" | tr -d ':')" > "$P" && log "bluetooth: factory address passed to driver" || log "bluetooth: write failed"
fi
exit "$efs_rc"
