#!/bin/bash
# Owner present. Verify frozen inputs, sample only the awake PMIC clock and restore stock.
set -uo pipefail
umask 077
cd "$(dirname "$0")/../.." || exit 1
ip=${1:?usage: run_m13rtca.sh BASELINE_WIFI_IP [TAG]}
tag=${2:-m13rtca}
case "$tag" in m13rtca|m13rtcb300|m13rtcu|m13rtcv) ;; *) exit 2 ;; esac
raw=src/m12/$tag-raw
sha256sum --check --quiet "reference/m13-power/$tag-inputs.sha256" || exit 1
mkdir "$raw" || exit 1
python3 -I tools/m54/watch_ssh.py "$raw/ssh.txt" 260 > "$raw/watch.txt" 2>&1 &
watch_pid=$!
DT_IMG=src/m10/dt-$tag.img tools/m32_run_test.sh "src/m10/boot-$tag.img" "$raw/dump.txt" "$ip" 1080     > "$raw/run.txt" 2>&1 &
runner_pid=$!
sample_rc=1
if wait "$watch_pid"; then
    timeout 30 ssh -o BatchMode=yes -o ConnectTimeout=6 -o StrictHostKeyChecking=yes \
        -o HostKeyAlias=192.168.0.171 root@10.15.19.82 sh \
        < <(case "$tag" in
            m13rtcu) printf '%s\n' 'M13_RTC_SAMPLE=update' ;;
            m13rtcv) printf '%s\n' 'M13_RTC_SAMPLE=registers' ;;
        esac
        cat tools/m12/collect_m13rtca.sh) > "$raw/live.txt" 2>&1
    sample_rc=$?
    cat "$raw/live.txt"
fi
wait "$runner_pid"
runner_rc=$?
cat "$raw/run.txt"
if grep -q '^PRE-FLIGHT: ALL CHECKS PASSED$' "$raw/run.txt"; then
    if ! timeout 12 ssh -o BatchMode=yes root@"$ip" cat /run/e2fsck.out > "$raw/baseline-fsck.txt"; then
        echo 'Stock fsck readout missing'
        sample_rc=1
    fi
fi
if [ -s "$raw/ssh.profile-uuid" ]; then
    nmcli connection delete uuid "$(cat "$raw/ssh.profile-uuid")"
fi
printf 'runner=%s RTC_sample=%s\n' "$runner_rc" "$sample_rc"
if [ "$runner_rc" -ne 0 ]; then
    exit "$runner_rc"
fi
exit "$sample_rc"
