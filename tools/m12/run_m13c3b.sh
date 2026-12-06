#!/bin/bash
# Run only with owner present and the baseline recovery path available.
# The test condition starts after SSH. The standard runner owns stock rollback.
set -uo pipefail
umask 077
cd "$(dirname "$0")/../.." || exit 1
ip=${1:?usage: run_m13c3b.sh BASELINE_WIFI_IP}
raw=src/m12/m13c3b-raw
manifest=reference/m13-power/m13c3b-inputs.json
python3 -I - "$manifest" <<'PY' || exit 1
import hashlib
import json
from pathlib import Path
import sys

manifest = json.loads(Path(sys.argv[1]).read_text())
for name, expected in manifest["files"].items():
    with Path(name).open("rb") as handle:
        if hashlib.file_digest(handle, "sha256").hexdigest() != expected["sha256"]:
            raise SystemExit(f"Input hash mismatch: {name}")
print("M13C3B input hashes verified")
PY
mkdir "$raw" || exit 1
ssh_options=(-o BatchMode=yes -o ConnectTimeout=6 -o ServerAliveInterval=5
    -o ServerAliveCountMax=2 -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171)
target=root@10.15.19.82

python3 -I tools/m54/watch_ssh.py "$raw/ssh.txt" 260 > "$raw/watch.txt" 2>&1 &
watch_pid=$!
DT_IMG=src/m10/dt-m13c3b.img tools/m32_run_test.sh src/m10/boot-m13c3b.img "$raw/dump.txt" "$ip" 1080     > "$raw/run.txt" 2>&1 &
runner_pid=$!
collector_rc=1
if wait "$watch_pid"; then
    collector_sha=$(sha256sum tools/m12/collect_m13c3b.sh | cut -d ' ' -f 1)
    timeout 20 ssh "${ssh_options[@]}" "$target" '
        case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
        umask 077
        test ! -e /run/m13c3b-live.txt || exit 1
        cat > /run/m13c3b-collector.sh &&
        printf "%s  %s\n" '"$collector_sha"' /run/m13c3b-collector.sh | sha256sum -c --quiet &&
        command -v taskset >/dev/null || exit 1
        setsid nohup taskset 0x2 sh /run/m13c3b-collector.sh > /run/m13c3b-live.txt 2>&1 < /dev/null &
        exit 0' < tools/m12/collect_m13c3b.sh
    launch_rc=$?
    if [ "$launch_rc" -eq 0 ]; then
        for (( attempt=0; attempt<28; attempt++ )); do
            if timeout 8 ssh "${ssh_options[@]}" "$target" cat /run/m13c3b-live.txt > "$raw/live.tmp"; then
                mv "$raw/live.tmp" "$raw/live.txt"
                if grep -q '^M13C3_DONE ' "$raw/live.txt"; then
                    collector_rc=0
                    break
                fi
            fi
            sleep 12
        done
    fi
fi
# Wait even if the observation fails so the stock rollback still runs.
wait "$runner_pid"
runner_rc=$?
cat "$raw/run.txt"
if grep -q '^PRE-FLIGHT: ALL CHECKS PASSED$' "$raw/run.txt"; then
    if ! timeout 12 ssh -o BatchMode=yes root@"$ip" cat /run/e2fsck.out > "$raw/baseline-fsck.txt"; then
        echo 'Stock fsck readout missing'
        collector_rc=1
    fi
fi
if [ -s "$raw/ssh.profile-uuid" ]; then
    nmcli connection delete uuid "$(cat "$raw/ssh.profile-uuid")"
fi
printf 'runner=%s collector=%s\n' "$runner_rc" "$collector_rc"
if [ "$runner_rc" -ne 0 ]; then
    exit "$runner_rc"
fi
exit "$collector_rc"
