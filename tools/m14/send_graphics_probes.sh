#!/bin/bash
# Owner-present staging and execution over a verified SSH host key.
set -euo pipefail
cd "$(dirname "$0")/../.."
ip=${1:?usage: send_graphics_probes.sh PHONE_IP EXPECTED_KERNEL [BUILD_DIR]}
expected=${2:?provide 4.14 or 6.18}
out=${3:-src/m14/probes}
case "$expected" in 4.14|6.18) ;; *) exit 1;; esac
tar -cf - -C "$PWD/tools/m14" run_graphics_probes.sh -C "$(realpath "$out")" a50-gles-probe a50-vulkan-probe |
    ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171 -o ConnectTimeout=6 "root@$ip" '
        set -eu
        case "$(uname -r)" in '"$expected"'*) ;; *) exit 1;; esac
        umask 077
        dir=$(mktemp -d /run/m14-upload.XXXXXX)
        trap '\''rm -f "$dir/run_graphics_probes.sh" "$dir/a50-gles-probe" "$dir/a50-vulkan-probe"; rmdir "$dir"'\'' EXIT
        tar -xf - -C "$dir" run_graphics_probes.sh a50-gles-probe a50-vulkan-probe
        tar -cf - -C "$dir" a50-gles-probe a50-vulkan-probe | sh "$dir/run_graphics_probes.sh"
    '
