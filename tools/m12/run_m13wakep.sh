#!/bin/bash
# Owner present. Suspend device callbacks only; standard runner restores stock.
set -uo pipefail
umask 077
cd "$(dirname "$0")/../.." || exit 1
ip=${1:?usage: run_m13wakep.sh BASELINE_WIFI_IP [TAG] [c2off|c2offtrace|c2offclktrace|c2onclktrace|c2littleoffclktrace|c2bigoffclktrace]}
tag=${2:-m13wakep}
case "$tag" in m13wakep|m13wakeq|m13ufsa|m13ufsb|m13ufsc|m13ufsd|m13ufse) ;; *) exit 2 ;; esac
case ${3:-normal} in
    normal) suffix= ;;
    c2off) suffix=-c2off ;;
    c2offtrace) suffix=-c2offtrace ;;
    c2offclktrace) suffix=-c2offclktrace ;;
    c2onclktrace) suffix=-c2onclktrace ;;
    c2littleoffclktrace) suffix=-c2littleoffclktrace ;;
    c2bigoffclktrace) suffix=-c2bigoffclktrace ;;
    *) exit 2 ;;
esac
raw=src/m12/$tag$suffix-raw
sha256sum --check --quiet "reference/m13-power/$tag$suffix-inputs.sha256" || exit 1
mkdir "$raw" || exit 1

python3 -I tools/m54/watch_ssh.py "$raw/ssh.txt" 260 > "$raw/watch.txt" 2>&1 &
watch_pid=$!
DT_IMG=src/m10/dt-$tag.img tools/m32_run_test.sh "src/m10/boot-$tag.img" "$raw/dump.txt" "$ip" 1080     > "$raw/run.txt" 2>&1 &
runner_pid=$!

sample_rc=1
ssh_options=(-o BatchMode=yes -o ConnectTimeout=6 -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171)
target=root@10.15.19.82
if wait "$watch_pid"; then
    if [ -n "$suffix" ]; then
        {
            case "$suffix" in
                -c2onclktrace) printf '%s\n' 'M13_C2_MODE=on' ;;
                -c2littleoffclktrace) printf '%s\n' 'M13_C2_MODE=little-off' ;;
                -c2bigoffclktrace) printf '%s\n' 'M13_C2_MODE=big-off' ;;
            esac
            cat tools/m12/collect_m13wakeq_c2off.sh
            if [[ "$suffix" == *trace ]]; then
                if [[ "$suffix" == *clktrace ]]; then
                    printf '%s\n' "sh -s -- clk <<'M13_WAKE_TRACE'"
                else
                    printf '%s\n' "sh -s <<'M13_WAKE_TRACE'"
                fi
                cat tools/m12/collect_m13wake_trace.sh
            fi
            printf '%s\n' "sh -s <<'M13_WAKE_PLATFORM'"
            cat tools/m12/collect_m13wakep.sh
            printf '%s\n' M13_WAKE_PLATFORM
            if [[ "$suffix" == *trace ]]; then
                printf '%s\n' M13_WAKE_TRACE
            fi
        } > "$raw/collector.sh" || exit 1
    else
        cp tools/m12/collect_m13wakep.sh "$raw/collector.sh" || exit 1
    fi
    collector_sha=$(sha256sum "$raw/collector.sh" | cut -d ' ' -f 1)
    if timeout 16 ssh "${ssh_options[@]}" "$target" '
        case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
        umask 077
        cat > /run/m13wakep-collector.sh &&
        printf "%s  %s\n" '"$collector_sha"' /run/m13wakep-collector.sh | sha256sum -c --quiet || exit 1
        setsid nohup sh -c "while [ \"\$(systemctl is-system-running)\" != running ]; do sleep 2; done
            sh /run/m13wakep-collector.sh" > /run/m13wakep-live.txt 2>&1 < /dev/null &
        exit 0' < "$raw/collector.sh"; then
        for ((attempt=0; attempt<27; attempt++)); do
            if timeout 8 ssh "${ssh_options[@]}" "$target" cat /run/m13wakep-live.txt > "$raw/live.tmp"; then
                mv "$raw/live.tmp" "$raw/live.txt"
                if grep -q '^M13WAKEP_DONE' "$raw/live.txt" &&
                   { [ -z "$suffix" ] || grep -q '^M13WAKE_CONTROL_RESTORED=0$' "$raw/live.txt"; }; then
                    sample_rc=0
                    break
                fi
            fi
            sleep 8
        done
    fi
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
printf 'runner=%s wake_mask=%s\n' "$runner_rc" "$sample_rc"
if [ "$runner_rc" -ne 0 ]; then
    exit "$runner_rc"
fi
exit "$sample_rc"
