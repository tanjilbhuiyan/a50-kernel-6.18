#!/bin/sh
# Sample the PMIC RTC twice while the phone stays awake.
set -eu
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac

# Read the three retained slots after the test to identify the actual IPC request.
snapshot_bulk_queue() {
    base=$((0x02039000))
    table=$(busybox devmem "$((base + 0x6f08))" 32) || return
    [ "$((table % 4))" -eq 0 ] && [ "$((table + 3 * 0x48))" -le "$((0x15000))" ] || return 1
    channel=$((base + table + 2 * 0x48))
    id=$(busybox devmem "$channel" 32) || return
    len=$(busybox devmem "$((channel + 0x34))" 32) || return
    size=$(busybox devmem "$((channel + 0x38))" 32) || return
    [ "$((id))" -eq 2 ] && [ "$((len))" -eq 3 ] && [ "$((size))" -eq 16 ] || return 1
    for direction in TX RX; do
        case "$direction" in TX) offset=16 ;; RX) offset=40 ;; esac
        rear=$(busybox devmem "$((channel + offset))" 32) || return
        front=$(busybox devmem "$((channel + offset + 4))" 32) || return
        ring=$(busybox devmem "$((channel + offset + 8))" 32) || return
        for address in "$rear" "$front" "$ring"; do
            [ "$((address % 4))" -eq 0 ] && [ "$((address + 48))" -le "$((0x15000))" ] || return 1
        done
        printf '%s front=%s rear=%s\n' "$direction" \
            "$(busybox devmem "$((base + front))" 32)" "$(busybox devmem "$((base + rear))" 32)"
        for slot in 0 1 2; do
            printf '%s[%s]' "$direction" "$slot"
            for word in 0 1 2 3; do
                value=$(busybox devmem "$((base + ring + slot * 16 + word * 4))" 32) || return
                printf ' %s' "$value"
            done
            printf '\n'
        done
    done
}

case "${M13_RTC_SAMPLE:-time}" in
    update|registers)
        set -- /sys/bus/platform/drivers/s2mpu09-acpm/*/rtc_"$M13_RTC_SAMPLE"
        [ "$#" -eq 1 ] && [ -r "$1" ]
        rc=0
        if value=$(cat "$1"); then
            printf 'RTC_%s=%s\n' "$M13_RTC_SAMPLE" "$value"
        else
            rc=1
        fi
        if [ "$M13_RTC_SAMPLE" = registers ]; then
            snapshot_bulk_queue || printf 'RTC queue capture unavailable\n' >&2
        fi
        exit "$rc"
        ;;
    time) ;;
    *) exit 2 ;;
esac
set -- /sys/bus/platform/drivers/s2mpu09-acpm/*/rtc_sample
[ "$#" -eq 1 ] && [ -r "$1" ]

before=$(cat "$1")
sleep 3
after=$(cat "$1")
printf 'RTC_START=%s\nRTC_END=%s\n' "$before" "$after"
start=$(date -u -d "$before" +%s)
finish=$(date -u -d "$after" +%s)
delta=$((finish - start))
printf 'RTC_ADVANCED_SECONDS=%s\n' "$delta"
[ "$delta" -ge 2 ] && [ "$delta" -le 5 ]
systemctl show -p SystemState -p NFailedUnits -p NJobs
printf 'M13RTCA_DONE\n'
