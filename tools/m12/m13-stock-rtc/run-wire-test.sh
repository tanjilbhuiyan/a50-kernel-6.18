#!/bin/bash
# Owner present. One stock BOOT-only test with baseline BOOT rollback.
set -euo pipefail
umask 077
cd "$(dirname "$0")/../../.."

ip=${1:?usage: run-wire-test.sh BASELINE_WIFI_IP}
output=src/m12/m13rtc-stock-wire-raw
baseline=baseline/ut-26.04-2026-10-19-aa17rf2/boot.img
image=src/m12/boot-m13rtc-stock-wire.img
ssh_options=(-o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171)

phone() { ssh "${ssh_options[@]}" "root@$ip" "$@"; }
wait_phone() {
    local end=$((SECONDS + 150))
    while (( SECONDS < end )); do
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

sha256sum --check --quiet reference/m13-power/m13rtc-stock-wire-inputs.sha256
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

sample_rc=1
if wait_phone; then
    if phone "set -eu
        test \"\$(head -c $image_size /dev/disk/by-partlabel/boot | sha256sum | cut -d' ' -f1)\" = '$image_sha'
        cat /sys/class/rtc/rtc0/time
        sleep 2
        cat /sys/class/rtc/rtc0/time
        dmesg | grep 'a50-rtc-ipc:'" > "$output/rtc-wire.txt"; then
        sample_rc=0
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
wait_phone
tools/m24_preflight.sh "$ip" | tee "$output/postflight.txt"
phone cat /run/e2fsck.out > "$output/baseline-fsck.txt"
cat "$output/rtc-wire.txt" "$output/baseline-fsck.txt"
exit "$sample_rc"
