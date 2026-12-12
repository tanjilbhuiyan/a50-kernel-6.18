#!/bin/sh
# Run Android binaries supplied in a tar stream. Everything staged is in RAM.
set -eu
umask 077
dir=$(mktemp -d /run/a50-m14-graphics.XXXXXX)
pid=$(lxc-info -n android -p -H)
case "$pid" in ''|*[!0-9]*) exit 1;; esac
container_dev=/proc/$pid/root/dev
name=${dir##*/}
created=0
cleanup() {
    if [ "$created" = 1 ]; then
        rm -f "$container_dev/$name/a50-gles-probe" "$container_dev/$name/a50-vulkan-probe"
        rmdir "$container_dev/$name"
    fi
    rm -f "$dir/a50-gles-probe" "$dir/a50-vulkan-probe"
    rmdir "$dir"
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP
tar -x -C "$dir" -f - a50-gles-probe a50-vulkan-probe
mkdir -m 755 "$container_dev/$name"
created=1
printf 'kernel='; uname -r
for zone in /sys/class/thermal/thermal_zone*; do
    case "$(cat "$zone/type")" in
        BIG|LITTLE|big-thermal|little-thermal) printf '%s=' "$(cat "$zone/type")"; cat "$zone/temp";;
    esac
done
sha256sum "$dir"/a50-*-probe
rc=0
for probe in a50-gles-probe a50-vulkan-probe; do
    install -m 755 "$dir/$probe" "$container_dev/$name/$probe"
    if timeout -k 3 20 lxc-attach -n android --uid 1000 --gid 1003 -- "/dev/$name/$probe"; then
        printf '%s exit=0\n' "$probe"
    else
        printf '%s exit=%s\n' "$probe" "$?"
        if [ "$probe" = a50-vulkan-probe ]; then
            printf 'retry Vulkan with a process-local HAL search path\n'
            if timeout -k 3 20 lxc-attach -n android --uid 1000 --gid 1003 -- \
                /system/bin/env LD_LIBRARY_PATH=/vendor/lib64/hw "/dev/$name/$probe"; then
                printf '%s retry exit=0\n' "$probe"
                continue
            else
                printf '%s retry exit=%s\n' "$probe" "$?"
            fi
        fi
        rc=1
    fi
done
exit "$rc"
