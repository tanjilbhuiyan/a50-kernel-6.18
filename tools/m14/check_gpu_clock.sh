#!/bin/sh
# M14 diagnostic image only. Sample kbase's hardware counter at three stock G3D OPPs.
set -eu
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
set -- /sys/kernel/debug/*/a50_gpu_clock
[ "$#" -eq 1 ] && [ -r "$1" ] || { echo 'G3D counter probe unavailable'; exit 1; }
counter=$1
df=/sys/class/devfreq/11500000.mali
original_min=$(cat "$df/min_freq")
original_max=$(cat "$df/max_freq")
[ "$original_min" = 260000000 ] && [ "$original_max" = 1053000000 ]

restore() {
    printf '%s\n' "$original_min" > "$df/min_freq"
    printf '%s\n' "$original_max" > "$df/max_freq"
    printf 'restored_min_hz=%s restored_max_hz=%s\n' "$(cat "$df/min_freq")" "$(cat "$df/max_freq")"
}
trap restore EXIT
trap 'exit 1' HUP INT TERM

for requested in 260000000 683000000 1053000000; do
    for zone in /sys/class/thermal/thermal_zone*; do
        case "$(cat "$zone/type")" in
            big-thermal|little-thermal|g3d-thermal)
                temp=$(cat "$zone/temp")
                [ "$temp" -gt 0 ] && [ "$temp" -le 55000 ] || exit 2
                ;;
        esac
    done
    battery=$(cat /sys/class/power_supply/battery/temp)
    [ "$battery" -gt 0 ] && [ "$battery" -lt 400 ] || exit 2
    printf '%s\n' "$requested" > "$df/max_freq"
    printf '%s\n' "$requested" > "$df/min_freq"
    [ "$(cat "$df/cur_freq")" = "$requested" ]
    for sample in 1 2 3; do
        value=$(timeout 3 cat "$counter")
        printf 'G3D_SAMPLE target_hz=%s sample=%s %s\n' "$requested" "$sample" "$value"
    done
done
