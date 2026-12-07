#!/bin/bash
# M13.6 stock comparison: one stock BOOT-only boot with the logging-only trace kernel (m13slp-stock-dump.patch), one
# owner-woken system suspend, then baseline BOOT rollback. Owner present: flash approved per run, presses the power key
# when asked. Stock DTB/DTBO are never touched.
set -euo pipefail
umask 077
cd "$(dirname "$0")/../../.."

ip=${1:?usage: run-dump-test.sh BASELINE_WIFI_IP}
baseline=baseline/ut-26.04-2026-10-19-aa17rf2/boot.img
image=src/m13/boot-m13slp-stock.img
ssh_options=(-o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=5 -o ServerAliveCountMax=2
    -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171)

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

collect_trace() {
    phone "test \"\$(head -c $image_size /dev/disk/by-partlabel/boot | sha256sum | cut -d' ' -f1)\" = '$image_sha'" || return 1
    phone 'set -e; cat > /run/a50slp.sh
        setsid nohup sh /run/a50slp.sh > /run/a50slp.log 2>&1 < /dev/null &
        exit 0' <<'SH' || return 1
set -eu
stats=/sys/kernel/debug/suspend_stats
wake=/sys/kernel/wakeup_reasons
echo 'a50slp 240000000000' > /sys/power/wake_lock
trap 'echo a50slp > /sys/power/wake_unlock' EXIT
touch /run/a50slp.armed
sleep 45
{
    printf 'boot_id='; cat /proc/sys/kernel/random/boot_id
    printf 'before_wall='; date +%s
    printf 'before_success='; sed -n 's/^success: //p' "$stats"
    printf 'before_fail='; sed -n 's/^fail: //p' "$stats"
    for supply in ac usb; do
        printf '%s_online=' "$supply"
        cat "/sys/class/power_supply/$supply/online"
    done
    echo a50slp > /sys/power/wake_unlock
    rc=0
    echo mem > /sys/power/state || rc=$?
    echo 'a50slp 240000000000' > /sys/power/wake_lock
    printf 'mem_rc=%s\n' "$rc"
    printf 'after_wall='; date +%s
    printf 'after_success='; sed -n 's/^success: //p' "$stats"
    printf 'after_fail='; sed -n 's/^fail: //p' "$stats"
    printf 'last_suspend_time='; cat "$wake/last_suspend_time"
    printf 'last_resume_reason=\n'; cat "$wake/last_resume_reason"
    dmesg
} > /run/a50slp.tmp
mv /run/a50slp.tmp /run/a50slp.txt
# Keep the timed wake lock while the host retrieves the trace and reboots.
trap - EXIT
SH
    local armed=1
    for _ in {1..10}; do
        if phone 'test -f /run/a50slp.armed'; then armed=0; break; fi
        sleep 1
    done
    (( ! armed )) || return 1
    echo "[$(date +%T)] M13SLP_ARMED: unplug USB and blank the screen now. Wait for the Power prompt."
    # Avoid all traffic to the handset during the entry and the intended sleep interval.
    sleep 105
    echo "[$(date +%T)] M13SLP_PRESS_POWER: press Power once, then reconnect USB when the screen wakes."
    sleep 12
    wait_phone 185 || return 1
    phone 'test -s /run/a50slp.txt && cat /run/a50slp.txt' > "$output/dmesg.txt" || return 1
    local entry_lines resume_lines cpu_lines
    entry_lines=$(grep -c 'A50SLP enter' "$output/dmesg.txt" || true)
    resume_lines=$(grep -c 'A50SLP resume' "$output/dmesg.txt" || true)
    cpu_lines=$(grep -c 'A50SLP cpu_off' "$output/dmesg.txt" || true)
    if (( entry_lines < 31 || resume_lines < 31 || cpu_lines < 7 )); then
        echo "[$(date +%T)] M13SLP_INCOMPLETE: $entry_lines entry lines, $resume_lines resume lines, $cpu_lines cpu_off lines"
        return 1
    fi
    echo "[$(date +%T)] M13SLP_COLLECTED $entry_lines entry lines, $resume_lines resume lines, $cpu_lines cpu_off lines"
}

sha256sum --check --quiet reference/m13-power/m13slp-stock-inputs.sha256
image_size=$(stat -c %s "$image")
[[ "$image_size" -le 57671680 ]]
image_sha=$(sha256sum "$image" | cut -d' ' -f1)
output=$(mktemp -d src/m13/m13slp-stock-raw.XXXXXXXX)
echo "Evidence directory $output"
tools/m24_preflight.sh "$ip" | tee "$output/preflight.txt"
request_download
if ! heimdall flash --BOOT "$image" > "$output/test-flash.txt" 2>&1; then
    echo 'Test upload failed. Re-enter Download mode before restoring baseline BOOT.' >&2
    exit 3
fi
echo "[$(date +%T)] trace BOOT flashed; waiting for stock UT over Wi-Fi"
dump_rc=1
if wait_phone 240; then
    if collect_trace; then
        dump_rc=0
    else
        echo "[$(date +%T)] M13SLP_NO_RESULT (complete suspend trace was unavailable)"
    fi
    echo "[$(date +%T)] reconnect USB for the baseline BOOT restore if it is still unplugged"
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
phone 'cat /run/e2fsck.out' > "$output/fsck.txt"
grep ': clean,' "$output/fsck.txt"
expected=$(sed -n 's/^ *: values=//p' src/m10/b2-stock/post-b2a-calibration.txt | head -n 1)
observed=$(phone "amixer -c 0 cget 'name=TFA Calibration' | sed -n 's/^ *: values=//p'")
[[ -n "$expected" && "$expected" == "$observed" ]] || { echo 'Calibration differs or is unreadable.' >&2; exit 1; }
echo "[$(date +%T)] Stock verified; calibration matches the private record."
exit "$dump_rc"
