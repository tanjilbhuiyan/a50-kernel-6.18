#!/bin/sh
# Run the matched GLES probe under automatic G3D/MIF scaling with a private trace.
set -eu
export LC_ALL=C
stage=$1
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac

snapshot() {
    for dev in 11500000.mali bus-mif; do
        dir=/sys/class/devfreq/$dev
        printf '%s governor=%s min_hz=%s cur_hz=%s\n' "$dev" \
            "$(cat "$dir/governor")" "$(cat "$dir/min_freq")" "$(cat "$dir/cur_freq")"
        cat "$dir/trans_stat"
    done
}

for zone in /sys/class/thermal/thermal_zone*; do
    type=$(cat "$zone/type")
    case "$type" in
        big-thermal|little-thermal|g3d-thermal)
            temp=$(cat "$zone/temp")
            printf '%s=%s\n' "$type" "$temp"
            [ "$temp" -gt 0 ] && [ "$temp" -le 55000 ] || exit 1;;
    esac
done
battery=$(cat /sys/class/power_supply/battery/temp)
[ "$battery" -gt 0 ] && [ "$battery" -lt 400 ]

trace=/sys/kernel/tracing/instances/a50-m143h-load
mkdir "$trace"
cleanup() {
    printf '0\n' > "$trace/tracing_on"
    rmdir "$trace"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

echo '=== before workload ==='
snapshot
printf '1\n' > "$trace/events/devfreq/devfreq_monitor/enable"
printf '1\n' > "$trace/tracing_on"
tar -cf - -C "$stage" a50-gles-probe a50-vulkan-probe | sh "$stage/run_graphics_probes.sh"
sleep 5
printf '0\n' > "$trace/tracing_on"
echo '=== after workload ==='
snapshot
grep 'dev_name=11500000.mali ' "$trace/trace"
echo 'M143H_DONE'
