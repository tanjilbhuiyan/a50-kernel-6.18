#!/bin/bash
# Run the selected microSD diagnostic with the standard stock restore.
set -uo pipefail
umask 077
cd "$(dirname "$0")/../.." || exit 1
ip=${1:?usage: run_m15o.sh STOCK_IP [TEST_WIFI_IP] [m15o|m15p|m15q|m15r|m15s|m15t|m15u]}
wifi=${2:-}
tag=${3:-m15q}
case "$tag" in
    m15o|m15p|m15q|m15r|m15s|m15t|m15u) ;;
    *) exit 1;;
esac
collector=collect_m15_sd.sh
marker=M15_SD_DONE
# IMAGE GUARD: refuse to reboot the phone unless both images the tag needs exist and are readable.
[ -r "src/m10/boot-$tag.img" ] && [ -r "src/m10/dt-$tag.img" ] || {
    echo "FAIL: src/m10/boot-$tag.img and src/m10/dt-$tag.img must both exist; not touching the phone"; exit 1; }
raw=$(mktemp -d "src/m12/$tag-raw.XXXXXX") || exit 1
printf 'Evidence directory: %s\n' "$raw"
ssh_opts=(-o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=5 -o HostKeyAlias=192.168.0.171)
test_opts=("${ssh_opts[@]}" -o ServerAliveInterval=5 -o ServerAliveCountMax=2)

python3 -I - "reference/m12-power/$tag-build-results.json" <<'PY' || exit 1
import hashlib
import json
from pathlib import Path
import sys

for name, expected in json.loads(Path(sys.argv[1]).read_text())["files"].items():
    path = Path(name)
    with path.open("rb") as file:
        if path.stat().st_size != expected["size"] or hashlib.file_digest(file, "sha256").hexdigest() != expected["sha256"]:
            raise SystemExit(f"Input mismatch: {path}")
print("Build hashes verified")
PY
sha256sum "tools/m14/$collector" "$0" > "$raw/tools.sha256" || exit 1
tar -cf "$raw/collector.tar" -C tools/m14 "$collector" || exit 1
tools/m24_preflight.sh "$ip" > "$raw/preflight.txt" 2>&1 || { tail -n 12 "$raw/preflight.txt"; exit 1; }
tail -n 6 "$raw/preflight.txt"
expected=$(sed -n 's/^ *: values=//p' src/m10/b2-stock/post-b2a-calibration.txt | head -n1)
[ -n "$expected" ] || exit 1

python3 -I tools/m54/watch_ssh.py "$raw/ssh.txt" 320 > "$raw/watch.txt" 2>&1 &
watch_pid=$!
DT_IMG=src/m10/dt-$tag.img tools/m32_run_test.sh "src/m10/boot-$tag.img" "$raw/dump.txt" "$ip" 1080 > "$raw/run.txt" 2>&1 &
runner_pid=$!

targets=(root@10.15.19.82)
if [ -n "$wifi" ]; then targets+=("root@$wifi"); fi
target=
end=$((SECONDS + 390))
while (( SECONDS < end )) && kill -0 "$runner_pid" 2>/dev/null; do
    for endpoint in "${targets[@]}"; do
        if timeout 8 ssh "${test_opts[@]}" "$endpoint" '
            case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
            [ -d /sys/class/mmc_host/mmc0 ] &&
            [ "$(cut -d. -f1 /proc/uptime)" -ge 125 ]' 2>/dev/null; then
            target=$endpoint
            break 2
        fi
    done
    sleep 3
done

collector_rc=1
if [ -n "$target" ]; then
    printf 'Verified 6.18 SSH through %s\n' "$target"
    if timeout 15 ssh "${test_opts[@]}" "$target" '
        set -eu
        umask 077
        tag='"$tag"'
        stage=$(mktemp -d "/run/$tag.XXXXXX")
        tar -xf - -C "$stage"
        [ ! -e "/run/$tag-live.txt" ] || exit 1
        setsid nohup sh "$stage/'"$collector"'" "$stage" > "/run/$tag-live.txt" 2>&1 < /dev/null &
        exit 0' < "$raw/collector.tar"; then
        end=$((SECONDS + 220))
        while (( SECONDS < end )); do
            if timeout 12 ssh "${test_opts[@]}" "$target" cat "/run/$tag-live.txt" > "$raw/live.tmp"; then
                mv "$raw/live.tmp" "$raw/live.txt"
                if grep -Fxq "$marker" "$raw/live.txt"; then collector_rc=0; break; fi
            fi
            sleep 3
        done
    fi
fi
printf 'Collector status=%s. Waiting for timed stock restore.\n' "$collector_rc"
wait "$watch_pid" || true
wait "$runner_pid"
runner_rc=$?
cat "$raw/run.txt"

stock_rc=1
if grep -q '^PRE-FLIGHT: ALL CHECKS PASSED$' "$raw/run.txt"; then
    actual=$(timeout 15 ssh "${ssh_opts[@]}" root@"$ip" "amixer -c 0 cget 'name=TFA Calibration'" | sed -n 's/^ *: values=//p')
    if timeout 15 ssh "${ssh_opts[@]}" root@"$ip" cat /run/e2fsck.out > "$raw/baseline-fsck.txt" &&
        grep -Eq '(: clean,| files .* blocks| files, .* blocks)' "$raw/baseline-fsck.txt" &&
        ! grep -Eqi 'FILE SYSTEM WAS MODIFIED|UNEXPECTED INCONSISTENCY|WARNING|error' "$raw/baseline-fsck.txt" &&
        [ "$actual" = "$expected" ]; then
        stock_rc=0
        printf '[%(%T)T] Stock fsck clean and calibration matches\n' -1 | tee -a "$raw/run.txt"
    fi
fi
if [ -s "$raw/ssh.profile-uuid" ]; then
    nmcli connection delete uuid "$(cat "$raw/ssh.profile-uuid")"
fi
printf 'runner=%s collector=%s stock=%s\n' "$runner_rc" "$collector_rc" "$stock_rc" | tee -a "$raw/run.txt"
(( runner_rc == 0 && collector_rc == 0 && stock_rc == 0 ))
