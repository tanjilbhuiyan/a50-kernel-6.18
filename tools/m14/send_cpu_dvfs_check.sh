#!/bin/bash
# Stage the same ungated PMU comparison in RAM on a verified 6.18 boot.
set -euo pipefail
cd "$(dirname "$0")/../.."
ip=${1:?usage: send_cpu_dvfs_check.sh TEST_IP}
tar -cf - -C tools/m14 check_cpu_dvfs.sh cpu_mhz.py |
    ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171 -o ConnectTimeout=6 "root@$ip" '
        set -eu
        case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
        test ! -e /run/m14-dvfs-check
        umask 077
        mkdir /run/m14-dvfs-check
        tar -xf - -C /run/m14-dvfs-check check_cpu_dvfs.sh cpu_mhz.py
        setsid nohup sh -c '\''
            set -eu
            cd /run/m14-dvfs-check
            sh check_cpu_dvfs.sh early
            while [ "$(cut -d. -f1 /proc/uptime)" -lt 600 ]; do sleep 5; done
            [ "$(cut -d. -f1 /proc/uptime)" -lt 800 ]
            sh check_cpu_dvfs.sh late
        '\'' > /run/m14-dvfs-check/results.txt 2>&1 < /dev/null &
    '
