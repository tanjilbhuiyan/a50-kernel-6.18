#!/bin/bash
# Run a prepared M12.3 clock test with the owner present. Keep raw logs local.
set -euo pipefail
cd "$(dirname "$0")/../.."
ip=${1:?usage: run_m123_clocks.sh BASELINE_WIFI_IP TEST_TAG [BOOT DT]}
tag=${2:?missing test tag}
[[ $tag =~ ^m123[a-z0-9]+$ ]] || { echo "Invalid M12.3 tag"; exit 1; }
raw=src/m12/$tag-raw
boot=${3:-src/m10/boot-$tag.img}
dt=${4:-src/m10/dt-$tag.img}
python3 -I - "$tag" "$boot" "$dt" <<'PY'
import hashlib
import json
from pathlib import Path
import sys

tag, boot, dt = sys.argv[1:]
files = json.loads(Path(f'reference/m12-power/{tag}-inputs.json').read_text())['files']
for name in (boot, dt):
    assert name in files, f'missing manifest input {name}'
for name, expected in files.items():
    path = Path(name)
    with path.open('rb') as stream:
        digest = hashlib.file_digest(stream, 'sha256').hexdigest()
    assert path.stat().st_size == expected['size'] and digest == expected['sha256'], name
print('Input hashes match')
PY

umask 077
mkdir "$raw"
opts=(-o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171)
unset START_IN_DL
DT_IMG=$dt tools/m32_run_test.sh "$boot" "$raw/dump.txt" "$ip" 1080 > "$raw/run.txt" 2>&1 &
runner=$!
while kill -0 "$runner" 2>/dev/null; do
    if rg -q 'flashing our DT' "$raw/run.txt"; then
        break
    fi
    sleep 2
done

if kill -0 "$runner" 2>/dev/null && python3 -I tools/m54/watch_ssh.py "$raw/ssh.txt" 260 > "$raw/watch.txt" 2>&1; then
    timeout 1000 ssh "${opts[@]}" -o ServerAliveInterval=5 -o ServerAliveCountMax=2 root@10.15.19.82 sh -s \
        > "$raw/clocks.txt" 2>&1 <<'REMOTE' || true
export LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
for target in 120 400 830; do
    while read -r up rest < /proc/uptime; do
        [ "${up%%.*}" -ge "$target" ] && break
        sleep 2
    done
    printf '\n=== %s seconds ===\n' "$up"
    grep -E 'dout_cmu_peri_bus|mout_pll_peri_bus_user|gout_peri_i2c_[0-6]_pclk|dout_clk_apm_bus|gout_cmu_cmgp_bus|dout_clk_cmgp_i2c|gout_clk_cmgp_i2c_cmgp00' /sys/kernel/debug/clk/clk_summary
    for adapter in /sys/class/i2c-adapter/i2c-*; do
        test -d "$adapter" && printf '%s %s\n' "${adapter##*/}" "$(cat "$adapter/name")"
    done
    for device in /sys/bus/i2c/devices/*-00*; do
        test -r "$device/name" && printf '%s %s\n' "${device##*/}" "$(cat "$device/name")"
    done
    grep -E 'mip4_ts|gpio-keys|tfa9872' /proc/interrupts
    systemctl show -p SystemState -p NFailedUnits -p NJobs
    findmnt -no TARGET,OPTIONS /userdata
    dmesg | grep -aE 'invalid index|cannot get clock|Failed to get clock|soft lockup|hard LOCKUP|PAGE FAULT|Internal error|Kernel panic'
done
echo M123_CLOCKS_DONE
REMOTE
fi

result=0
wait "$runner" || result=$?
cat "$raw/run.txt"
if rg -q '^PRE-FLIGHT: ALL CHECKS PASSED$' "$raw/run.txt"; then
    if ! ssh "${opts[@]}" "root@$ip" 'cat /run/e2fsck.out' > "$raw/baseline-fsck.txt"; then
        echo 'Stock fsck readout failed'
        result=1
    fi
fi
if [[ -s $raw/ssh.profile-uuid ]]; then
    nmcli connection delete uuid "$(cat "$raw/ssh.profile-uuid")"
fi
exit "$result"
