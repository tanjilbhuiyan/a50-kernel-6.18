#!/bin/bash
# Compare ungated M14 images at two uptimes, under the normal rollback runner.
set -uo pipefail
umask 077
cd "$(dirname "$0")/../.." || exit 1
tag=${1:?usage: run_m14_dvfs_check.sh IMAGE_TAG STOCK_IP [TEST_WIFI_IP]}
ip=${2:?provide the current stock IP}
wifi=${3:-}
case "$tag" in m142h|m142p|m143b|m143c|m143d) ;; *) exit 1;; esac
raw=src/m12/${tag}-pmu-raw
ssh_opts=(-o BatchMode=yes -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171 -o ConnectTimeout=5)
usb=10.15.19.82
boot=src/m10/boot-$tag.img
dt=src/m10/dt-$tag.img

python3 -I - "$tag" "$boot" "$dt" <<'PY' || exit 1
import hashlib
import json
from pathlib import Path
import sys

tag, *images = sys.argv[1:]
manifest = json.loads(Path(f'reference/m13-power/{tag}-inputs.json').read_text())['files']
for name in images:
    image = Path(name)
    with image.open('rb') as stream:
        digest = hashlib.file_digest(stream, 'sha256').hexdigest()
    if {'size': image.stat().st_size, 'sha256': digest} != manifest[name]:
        raise SystemExit(f'Input mismatch: {name}')
    print(f'{digest}  {name}')
PY
mkdir "$raw" || exit 1
sha256sum "$boot" "$dt" tools/m14/{cpu_mhz.py,check_cpu_dvfs.sh,send_cpu_dvfs_check.sh} > "$raw/sha256sums.txt"
python3 -I tools/m54/watch_ssh.py "$raw/ssh.txt" 260 > "$raw/watch.txt" 2>&1 &
watch_pid=$!
DT_IMG="$dt" tools/m32_run_test.sh "$boot" "$raw/dump.txt" "$ip" 1080 > "$raw/run.txt" 2>&1 &
runner_pid=$!

target=
for (( end=SECONDS+260; SECONDS < end; )); do
    if [ -s "$raw/ssh.txt" ]; then target=$usb; break; fi
    if [ -n "$wifi" ] && timeout 6 ssh "${ssh_opts[@]}" "root@$wifi" uname -r 2>/dev/null | grep -q '^6\.18'; then
        target=$wifi
        break
    fi
    kill -0 "$runner_pid" 2>/dev/null || break
    sleep 2
done
collector_rc=1
if [ -n "$target" ] && timeout 25 bash tools/m14/send_cpu_dvfs_check.sh "$target"; then
    printf 'PMU probe started for %s\n' "$tag"
    while kill -0 "$runner_pid" 2>/dev/null; do
        if grep -q 'Download mode detected after test boot' "$raw/run.txt"; then break; fi
        if timeout 10 ssh "${ssh_opts[@]}" "root@$target" cat /run/m14-dvfs-check/results.txt > "$raw/live.tmp"; then
            mv "$raw/live.tmp" "$raw/live.txt"
            if grep -q '^M14_DVFS_DONE phase=late ' "$raw/live.txt"; then
                collector_rc=0
                cat "$raw/live.txt"
                break
            fi
        fi
        sleep 5
    done
fi
wait "$watch_pid" || true
wait "$runner_pid"
runner_rc=$?
cat "$raw/run.txt"

stock_rc=1
if grep -q '^PRE-FLIGHT: ALL CHECKS PASSED$' "$raw/run.txt"; then
    if timeout 15 ssh "${ssh_opts[@]}" "root@$ip" cat /run/e2fsck.out > "$raw/fsck.txt" &&
        grep -Eq '(: clean,| files .* blocks| files, .* blocks)' "$raw/fsck.txt" &&
        ! grep -Eqi 'FILE SYSTEM WAS MODIFIED|UNEXPECTED INCONSISTENCY|WARNING|error' "$raw/fsck.txt"; then
        expected=$(sed -n 's/^ *: values=//p' src/m10/b2-stock/post-b2a-calibration.txt | head -n1)
        actual=$(timeout 15 ssh "${ssh_opts[@]}" "root@$ip" "amixer -c 0 cget 'name=TFA Calibration'" | sed -n 's/^ *: values=//p')
        if [ -n "$expected" ] && [ "$actual" = "$expected" ]; then
            printf '[%(%T)T] Stock fsck clean and calibration matches\n' -1 | tee -a "$raw/run.txt"
            stock_rc=0
        fi
    fi
fi
if [ -s "$raw/ssh.profile-uuid" ]; then nmcli connection delete uuid "$(cat "$raw/ssh.profile-uuid")"; fi
printf 'runner=%s collector=%s stock=%s\n' "$runner_rc" "$collector_rc" "$stock_rc"
(( runner_rc == 0 && collector_rc == 0 && stock_rc == 0 ))
