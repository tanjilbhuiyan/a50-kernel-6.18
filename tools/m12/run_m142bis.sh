#!/bin/bash
# Single m142bis boot with the real-load collector and the normal 900 s rollback.
set -uo pipefail
umask 077
cd "$(dirname "$0")/../.." || exit 1
ip=${1:?usage: run_m142bis.sh BASELINE_WIFI_IP [TEST_WIFI_IP]}
wifi=${2:-}
raw=src/m12/m142bis-raw
manifest=reference/m13-power/m142bis-inputs.json
collector=tools/m12/collect_m142bis.sh
ssh_opts=(-o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=6)
usb_opts=("${ssh_opts[@]}" -o HostKeyAlias=192.168.0.171 -o ServerAliveInterval=4 -o ServerAliveCountMax=2)
usb=root@10.15.19.82

python3 -I - "$manifest" <<'PY' || exit 1
import hashlib
import json
from pathlib import Path
import sys

for name, expected in json.loads(Path(sys.argv[1]).read_text())['files'].items():
    path = Path(name)
    with path.open('rb') as file:
        if path.stat().st_size != expected['size'] or hashlib.file_digest(file, 'sha256').hexdigest() != expected['sha256']:
            raise SystemExit(f'Input mismatch: {path}')
print('m142bis input hashes verified')
PY
mkdir "$raw" || exit 1
timeout 15 ssh "${ssh_opts[@]}" root@"$ip" '
    case "$(uname -r)" in 4.14*) ;; *) exit 1;; esac
    nmcli -t -f NAME con show
    grep -h "^ssid=" /etc/NetworkManager/system-connections/* 2>/dev/null | cut -d= -f2-' \
    | grep -v -E '^((lo|ril_[0-9]+|rndis0))?$' | sort -u > "$raw/.redact" || exit 1

python3 -I tools/m54/watch_ssh.py "$raw/ssh.txt" 260 > "$raw/watch.txt" 2>&1 &
watch_pid=$!
DT_IMG=src/m10/dt-m142e.img tools/m32_run_test.sh src/m10/boot-m142e.img "$raw/dump.txt" "$ip" 1080 > "$raw/run.txt" 2>&1 &
runner_pid=$!
collector_rc=1
target=
for (( end=SECONDS+260; SECONDS < end; )); do
    [ -s "$raw/ssh.txt" ] && { target=$usb; break; }
    if [ -n "$wifi" ] && timeout 6 ssh "${usb_opts[@]}" "root@$wifi" uname -r 2>/dev/null | grep -q '^6\.18'; then
        target=root@$wifi
        printf 'Verified 6.18 SSH over Wi-Fi\n' > "$raw/transport.txt"
        break
    fi
    kill -0 "$runner_pid" 2>/dev/null || break
    sleep 2
done
if [ -n "$target" ]; then
    hash=$(sha256sum "$collector" | cut -d ' ' -f 1)
    if timeout 15 ssh "${usb_opts[@]}" "$target" '
        case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
        umask 077
        test ! -e /run/m142bis-live.txt && cat > /run/m142bis.sh &&
        echo '"$hash"' /run/m142bis.sh | sha256sum -c --quiet || exit 1
        setsid nohup sh /run/m142bis.sh > /run/m142bis-live.txt 2>&1 < /dev/null &
        exit 0' < "$collector"; then
        end=$((SECONDS + 460))
        while (( SECONDS < end )) && kill -0 "$runner_pid" 2>/dev/null; do
            if timeout 10 ssh "${usb_opts[@]}" "$target" cat /run/m142bis-live.txt > "$raw/live.tmp"; then
                mv "$raw/live.tmp" "$raw/live.txt"
                if grep -q '^M142BIS_DONE ' "$raw/live.txt"; then
                    collector_rc=0
                    break
                fi
                if grep -q '^M142BIS_ABORT ' "$raw/live.txt"; then break; fi
            fi
            sleep 5
        done
    fi
fi
wait "$watch_pid" || true
wait "$runner_pid"
runner_rc=$?
cat "$raw/run.txt"

stock_rc=1
if grep -q '^PRE-FLIGHT: ALL CHECKS PASSED$' "$raw/run.txt"; then
    expected=$(sed -n 's/^ *: values=//p' src/m10/b2-stock/post-b2a-calibration.txt | head -n1)
    actual=$(timeout 15 ssh "${ssh_opts[@]}" root@"$ip" "amixer -c 0 cget 'name=TFA Calibration'" | sed -n 's/^ *: values=//p')
    if timeout 15 ssh "${ssh_opts[@]}" root@"$ip" cat /run/e2fsck.out > "$raw/baseline-fsck.txt" &&
        grep -Eq '(: clean,| files .* blocks| files, .* blocks)' "$raw/baseline-fsck.txt" &&
        ! grep -Eqi 'FILE SYSTEM WAS MODIFIED|UNEXPECTED INCONSISTENCY|WARNING|error' "$raw/baseline-fsck.txt" &&
        [ -n "$expected" ] && [ "$actual" = "$expected" ]; then
        stock_rc=0
        printf '[%(%T)T] Stock fsck clean and calibration matches\n' -1 | tee -a "$raw/run.txt"
    fi
fi
if [ -s "$raw/ssh.profile-uuid" ]; then
    nmcli connection delete uuid "$(cat "$raw/ssh.profile-uuid")"
fi
printf 'runner=%s collector=%s stock=%s\n' "$runner_rc" "$collector_rc" "$stock_rc"
(( runner_rc == 0 && collector_rc == 0 && stock_rc == 0 ))
