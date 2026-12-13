#!/bin/sh
# Verify the MIF devfreq follower at idle, 683 MHz G3D and during matched GLES.
set -eu
export LC_ALL=C
stage=$1
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
gpu=/sys/class/devfreq/11500000.mali
mif=/sys/class/devfreq/bus-mif
clock=/sys/kernel/debug/clk/mif/clk_rate
[ "$(cat "$mif/governor")" = passive ]
floor=$(cat "$gpu/min_freq")
restore_floor() { printf '%s\n' "$floor" > "$gpu/min_freq"; }
trap restore_floor EXIT
trap 'exit 1' HUP INT TERM

expect_pair() {
    gpu_hz=$(cat "$gpu/cur_freq")
    mif_hz=$(cat "$mif/cur_freq")
    accepted_hz=$(cat "$clock")
    printf 'gpu_hz=%s mif_devfreq_hz=%s mif_accepted_hz=%s\n' "$gpu_hz" "$mif_hz" "$accepted_hz"
    [ "$gpu_hz" = "$1" ] && [ "$mif_hz" = "$2" ] && [ "$accepted_hz" = "$2" ]
}

wait_pair() {
    for attempt in 1 2 3 4 5; do
        if expect_pair "$1" "$2"; then return 0; fi
        sleep 1
    done
    return 1
}

printf 'available_mif_hz='; cat "$mif/available_frequencies"
echo '=== idle ==='
wait_pair 260000000 1014000000
echo '=== intermediate floor ==='
printf '%s\n' 683000000 > "$gpu/min_freq"
wait_pair 683000000 1539000000
restore_floor
wait_pair 260000000 1014000000

echo '=== matched GLES at 1053 MHz ==='
timeout -k 3 25 sh "$stage/collect_m143f.sh" "$stage" &
load_pid=$!
if wait_pair 1053000000 2093000000; then
    wait "$load_pid"
else
    wait "$load_pid" || true
    exit 1
fi

echo '=== release ==='
wait_pair 260000000 1014000000
cat "$mif/trans_stat"
echo 'M143G_DONE'
