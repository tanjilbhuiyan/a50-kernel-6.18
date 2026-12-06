#!/bin/bash
# Owner present. Run against verified stock only. The module is staged in RAM.
set -euo pipefail
baseline_ip=${1:?usage: collect.sh BASELINE_WIFI_IP MODULE}
module=${2:?usage: collect.sh BASELINE_WIFI_IP MODULE}
module_sha=$(sha256sum < "$module")
module_sha=${module_sha%% *}
printf '%s  %s\n' "$module_sha" "$module"
timeout 30 ssh -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=yes \
    -o HostKeyAlias=192.168.0.171 "root@$baseline_ip" "module_sha=$module_sha; "'
    set -eu
    [ "$(uname -r)" = "4.14.194 - Mint-user 1763150940" ]
    case "$(cat /sys/class/rtc/rtc0/name)" in
        s2mpu09-rtc|"s2mpu09-rtc s2mpu09-rtc") ;;
        *) exit 1 ;;
    esac
    trap "exit 1" HUP INT TERM
    umask 077
    dir=$(mktemp -d /run/a50-stock-rtc.XXXXXX)
    loaded=0
    cleanup() {
        if [ "$loaded" = 1 ]; then rmmod a50_stock_rtc; fi
        rm -f "$dir/a50-stock-rtc.ko"
        rmdir "$dir"
    }
    trap cleanup EXIT
    cat > "$dir/a50-stock-rtc.ko"
    printf "%s  %s\n" "$module_sha" "$dir/a50-stock-rtc.ko" | sha256sum -c
    busybox insmod "$dir/a50-stock-rtc.ko"
    loaded=1
    printf "RTC_START="
    cat /sys/class/rtc/rtc0/time
    sleep 2
    printf "RTC_END="
    cat /sys/class/rtc/rtc0/time
    rmmod a50_stock_rtc
    loaded=0
    dmesg | grep "a50-stock-rtc:"
    ' < "$module"
