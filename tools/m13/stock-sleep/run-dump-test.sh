#!/bin/bash
# M13.6 stock comparison: one stock BOOT-only boot with the logging-only trace kernel (m13slp-stock-dump.patch), one
# owner-woken system suspend, then baseline BOOT rollback. Owner present: flash approved per run, presses the power key
# when asked. Stock DTB/DTBO are never touched.
set -euo pipefail
umask 077
cd "$(dirname "$0")/../../.."

ip=${1:?usage: run-dump-test.sh BASELINE_WIFI_IP}
output=src/m13/m13slp-stock-raw
baseline=baseline/ut-26.04-2026-10-19-aa17rf2/boot.img
image=src/m13/boot-m13slp-stock.img
ssh_options=(-o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171)

phone() { ssh "${ssh_options[@]}" "root@$ip" "$@"; }
wake_wifi() { ping -c1 -W1 -b "${ip%.*}.255" >/dev/null 2>&1 || true; }
wait_phone() {
    local end=$((SECONDS + ${1:-150}))
    while (( SECONDS < end )); do
        wake_wifi
        if phone true 2>/dev/null; then return 0; fi
        sleep 3
    done
    return 1
}
download() { lsusb -d 04e8:685d | cut -d: -f1 || true; }
wait_download() {
    local first end=$((SECONDS + 90))
    while (( SECONDS < end )); do
        first=$(download)
        if [[ -n "$first" ]]; then
            sleep 10
            if [[ "$first" == "$(download)" ]]; then return 0; fi
        fi
        sleep 2
    done
    return 1
}
request_download() {
    phone "sync; setsid nohup sh -c 'sleep 2; systemctl reboot --reboot-argument=download' >/dev/null 2>&1 < /dev/null &" || true
    wait_download
}

sha256sum --check --quiet reference/m13-power/m13slp-stock-inputs.sha256
image_size=$(stat -c %s "$image")
[[ "$image_size" -le 57671680 ]]
image_sha=$(sha256sum "$image" | cut -d' ' -f1)
mkdir "$output"
tools/m24_preflight.sh "$ip" | tee "$output/preflight.txt"
request_download
if ! heimdall flash --BOOT "$image" > "$output/test-flash.txt" 2>&1; then
    echo 'Test upload failed. Re-enter Download mode before restoring baseline BOOT.' >&2
    exit 3
fi
echo "[$(date +%T)] trace BOOT flashed; waiting for stock UT over Wi-Fi"
dump_rc=1
if wait_phone 240; then
    phone "set -eu
        test \"\$(head -c $image_size /dev/disk/by-partlabel/boot | sha256sum | cut -d' ' -f1)\" = '$image_sha'
        uname -r
        rm -f /run/a50slp.txt
        cat > /run/a50slp.sh <<'SH'
#!/bin/sh
# suspend now; on resume take a wakelock so autosuspend cannot hide the result, then save the trace
sleep 20
echo mem > /sys/power/state
echo a50slp > /sys/power/wake_lock
{ cat /sys/power/suspend_stats/success /sys/power/suspend_stats/fail; dmesg; } > /run/a50slp.txt
SH
        setsid nohup sh /run/a50slp.sh > /run/a50slp.log 2>&1 < /dev/null &
        echo started" > "$output/start.txt"
    echo "[$(date +%T)] M13SLP_SLEEP_IN_20S: the phone suspends in about 20 s; owner presses the power key ~20 s after that"
    if wait_phone 300 && phone 'for i in $(seq 1 30); do test -s /run/a50slp.txt && break; sleep 2; done; test -s /run/a50slp.txt; cat /run/a50slp.txt; echo a50slp > /sys/power/wake_unlock' > "$output/dmesg.txt"; then
        dump_rc=0
        echo "[$(date +%T)] M13SLP_COLLECTED $(grep -c 'A50SLP enter' "$output/dmesg.txt") enter lines, $(grep -c 'A50SLP cpu_off' "$output/dmesg.txt") cpu_off lines"
    else
        echo "[$(date +%T)] M13SLP_NO_RESULT (phone did not come back over Wi-Fi with the trace)"
    fi
    request_download || { echo 'Stock trace kernel did not reach Download mode for rollback.' >&2; exit 2; }
else
    echo 'Stock trace kernel did not return over SSH. Use Download mode to restore baseline BOOT.' >&2
    exit 2
fi
if ! heimdall flash --BOOT "$baseline" > "$output/restore-flash.txt" 2>&1; then
    echo 'Baseline upload failed. Re-enter Download mode before retrying the baseline BOOT restore.' >&2
    exit 3
fi
echo "[$(date +%T)] baseline BOOT restored; waiting for stock"
wait_phone 240 || { echo 'Stock did not come back over SSH after the restore.' >&2; exit 2; }
tools/m24_preflight.sh "$ip" | tee "$output/postflight.txt"
exit "$dump_rc"
