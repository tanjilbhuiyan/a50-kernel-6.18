#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
ip=${1:?usage: send_cpu_openssl_pmu.sh IP EXPECTED_KERNEL}
kernel=${2:?provide 4.14 or 6.18}
case "$kernel" in 4.14|6.18) ;; *) exit 1;; esac
tar -cf - -C tools/m14 cpu_openssl_pmu.py cpu_mhz.py |
    ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171 -o ConnectTimeout=6 "root@$ip" '
        set -eu
        case "$(uname -r)" in '"$kernel"'*) ;; *) exit 1;; esac
        umask 077
        dir=$(mktemp -d /run/m14-cpu-bench.XXXXXX)
        trap '\''rm -f "$dir/cpu_openssl_pmu.py" "$dir/cpu_mhz.py"; rmdir "$dir"'\'' EXIT
        tar -xf - -C "$dir" cpu_openssl_pmu.py cpu_mhz.py
        sha256sum "$dir/cpu_openssl_pmu.py" "$dir/cpu_mhz.py"
        timeout -k 2 16 python3 -I -B "$dir/cpu_openssl_pmu.py" 7
        sleep 12
        timeout -k 2 16 python3 -I -B "$dir/cpu_openssl_pmu.py" 1 7
    '
