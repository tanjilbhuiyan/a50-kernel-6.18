#!/bin/bash
# Present a bounded Vulkan cube through the installed libhybris Wayland WSI.
# The Ubuntu arm64 executable is staged under the user's volatile runtime dir.
set -euo pipefail
cd "$(dirname "$0")/../.."
ip=${1:?usage: run_vulkan_wayland.sh PHONE_IP EXPECTED_KERNEL [CUBE_BINARY]}
expected=${2:?provide 4.14 or 6.18}
cube=${3:-src/m14/vulkan-tools/noble/usr/bin/vkcube-wayland}
case "$expected" in 4.14|6.18) ;; *) exit 1;; esac
printf '%s  %s\n' 22dfda2766418fd05184ed2a294f9cfee19a3100a99f99bfddb098142a5d8d72 "$cube" | sha256sum -c --quiet
cube=$(realpath "$cube")
files=(-C "$(dirname "$cube")" "$(basename "$cube")")
if [ -n "${A50_WAYLAND_EXTENT_SO:-}" ]; then
    extent=$(realpath "$A50_WAYLAND_EXTENT_SO")
    [ "$(basename "$extent")" = a50-wayland-extent.so ]
    files+=(-C "$(dirname "$extent")" a50-wayland-extent.so)
fi

tar -cf - "${files[@]}" |
timeout -k 3 32 ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171 \
    -o ConnectTimeout=6 "phablet@$ip" '
        set -eu
        case "$(uname -r)" in '"$expected"'*) ;; *) exit 1;; esac
        printf "kernel=%s\n" "$(uname -r)"
        export XDG_RUNTIME_DIR=/run/user/$(id -u) WAYLAND_DISPLAY=wayland-0
        test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"
        umask 077
        stage=$(mktemp -d "$XDG_RUNTIME_DIR/a50-vulkan.XXXXXX")
        trap '\''rm -f "$stage/vkcube-wayland" "$stage/a50-wayland-extent.so"; rmdir "$stage"'\'' EXIT
        ulimit -c 0
        tar -xf - -C "$stage"
        chmod 700 "$stage/vkcube-wayland"
        sha256sum "$stage/vkcube-wayland"
        export GLIBC_TUNABLES=glibc.rtld.optional_static_tls=4096
        export HYBRIS_VULKANPLATFORM=wayland WAYLAND_DEBUG=client
        if [ -f "$stage/a50-wayland-extent.so" ]; then
            sha256sum "$stage/a50-wayland-extent.so"
            export A50_CUBE_PRELOAD="$stage/a50-wayland-extent.so"
        fi
        timeout -k 2 15 env LD_PRELOAD="${A50_CUBE_PRELOAD:-}" \
            "$stage/vkcube-wayland" --c 360 --width 320 --height 240 --suppress_popups
        echo VULKAN_WAYLAND_DONE
    '
