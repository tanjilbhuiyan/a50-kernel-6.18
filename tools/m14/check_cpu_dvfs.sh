#!/bin/sh
# Run with the stock-tested cpu_mhz.py beside it. 6.18 ungated images only.
set -eu
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
phase=${1:?provide early or late}
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
test ! -e /sys/module/clk_acpm/parameters/armed_mask
probe=$(dirname "$0")/cpu_mhz.py
policy= previous=
cleanup() { if [ -n "$previous" ]; then printf '%s\n' "$previous" > "$policy/scaling_governor"; fi; }
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

sample() {
    reading=$(python3 -I "$probe" "$1")
    case "$reading" in *' mhz='*) printf '%s\n' "$reading";; *) echo "$reading" >&2; return 1;; esac
}

case "$phase" in
    early) pairs='0:1:910000:702000 4:7:1248000:1040000';;
    late) pairs='0:1:806000:702000 4:7:1144000:1040000';;
    *) exit 1;;
esac
printf 'M14_DVFS_START phase=%s uptime=%s kernel=%s\n' "$phase" "$(cut -d' ' -f1 /proc/uptime)" "$(uname -r)"
for pair in $pairs; do
    IFS=: read -r cluster cpu target alternate <<EOF
$pair
EOF
    policy=/sys/devices/system/cpu/cpufreq/policy$cluster
    previous=$(cat "$policy/scaling_governor")
    printf 'userspace\n' > "$policy/scaling_governor"
    before=$(sample "$cpu")
    cached=$(cat "$policy/scaling_cur_freq")
    if [ "$cached" = "$target" ]; then target=$alternate; fi
    printf '%s\n' "$target" > "$policy/scaling_setspeed"
    after=$(sample "$cpu")
    printf 'M14_DVFS_REQUEST policy=%s requested_khz=%s cache_before=%s cache_after=%s before=[%s] after=[%s]\n' \
        "$cluster" "$target" "$cached" "$(cat "$policy/scaling_cur_freq")" "$before" "$after"
    cleanup
    previous=
done
dmesg | awk '/rejected rate|Timeout! ch:0 / { print "M14_DVFS_FW " $0 }'
printf 'M14_DVFS_DONE phase=%s uptime=%s\n' "$phase" "$(cut -d' ' -f1 /proc/uptime)"
