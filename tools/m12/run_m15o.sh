#!/bin/bash
# Run the selected bus diagnostic with matched GLES and the standard stock restore.
set -uo pipefail
umask 077
cd "$(dirname "$0")/../.." || exit 1
ip=${1:?usage: run_m143f.sh STOCK_IP [TEST_WIFI_IP] [m143f|m143g|m143h]}
wifi=${2:-}
tag=${3:-m143f}
probes=(a50-gles-probe)
case "$tag" in
    m143f) collectors=(collect_m143f.sh); marker=M143F_DONE;;
    m143g) collectors=(collect_m143g.sh collect_m143f.sh); marker=M143G_DONE;;
    m143h) collectors=(collect_m143h.sh run_graphics_probes.sh); probes+=(a50-vulkan-probe); marker=M143H_DONE;;
    m143i) collectors=(collect_m143i.sh); marker=M143I_DONE;;
    m144a) collectors=(collect_m144a.sh run_graphics_probes.sh); probes+=(a50-vulkan-probe); marker=M144A_DONE;;
    m15a) collectors=(collect_m15a.sh); marker=M15A_DONE;;
    m15b) collectors=(collect_m15b.sh); marker=M15B_DONE;;
    m15c) collectors=(collect_m15c.sh); marker=M15C_DONE;;
    m15d) collectors=(collect_m15d.sh); marker=M15D_DONE;;
    m15e) collectors=(collect_m15d.sh); marker=M15D_DONE;;
    m15f) collectors=(collect_m15d.sh); marker=M15D_DONE;;
    m15k) collectors=(collect_m15g.sh); marker=M15G_DONE;;
    m15l) collectors=(collect_m15g.sh); marker=M15G_DONE;;
    m15m) collectors=(collect_m15g.sh); marker=M15G_DONE;;
    m15n) collectors=(collect_m15g.sh); marker=M15G_DONE;;
    m15o) collectors=(collect_m15g.sh); marker=M15G_DONE;;
    *) exit 1;;
esac
# IMAGE GUARD: refuse to reboot the phone unless both images the tag needs exist and are readable.
[ -r "src/m10/boot-$tag.img" ] && [ -r "src/m10/dt-$tag.img" ] || {
    echo "FAIL: src/m10/boot-$tag.img and src/m10/dt-$tag.img must both exist; not touching the phone"; exit 1; }
raw=$(mktemp -d "src/m12/$tag-raw.XXXXXX") || exit 1
printf 'Evidence directory: %s\n' "$raw"
ssh_opts=(-o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=5 -o HostKeyAlias=192.168.0.171)
test_opts=("${ssh_opts[@]}" -o HostKeyAlias=192.168.0.171 -o ServerAliveInterval=5 -o ServerAliveCountMax=2)
probe_dir=src/m14/probes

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
printf '%s  %s\n' 811a10ca3ff0ea6ca43904ff172fa2c498c295c99614916ddfbc08ff25b0b68d "$probe_dir/a50-gles-probe" | sha256sum -c --quiet || exit 1
if [ "$tag" = m143h ]; then
    printf '%s  %s\n' 3dd4bc7b1906839a0b83c49550bf77e5ca81d3eac4f8fce2baae41a60abcb988 "$probe_dir/a50-vulkan-probe" | sha256sum -c --quiet || exit 1
fi
sha256sum "${collectors[@]/#/tools/m14/}" "${probes[@]/#/$probe_dir/}" "$0" > "$raw/tools.sha256"
tar -cf "$raw/collector.tar" -C tools/m14 "${collectors[@]}" -C "$(realpath "$probe_dir")" "${probes[@]}" || exit 1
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
            [ "$(lxc-info -n android -s -H)" = RUNNING ] &&
            [ -r /sys/class/devfreq/11500000.mali/min_freq ] &&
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
        setsid nohup sh "$stage/collect_$tag.sh" "$stage" > "/run/$tag-live.txt" 2>&1 < /dev/null &
        exit 0' < "$raw/collector.tar"; then
        end=$((SECONDS + 90))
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
