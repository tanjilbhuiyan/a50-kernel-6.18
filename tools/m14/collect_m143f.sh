#!/bin/sh
# Run the same GLES probe as m143d with the G3D floor temporarily at 1053 MHz.
set -eu
export LC_ALL=C
umask 077

case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
stage=$1
devfreq=/sys/class/devfreq/11500000.mali
requested=1053000000
[ "$(cat "$devfreq/max_freq")" = "$requested" ]
floor=$(cat "$devfreq/min_freq")
pid=$(lxc-info -n android -p -H)
case "$pid" in ''|0|*[!0-9]*) exit 1;; esac
container_dev=/proc/$pid/root/dev
placed=$(mktemp -d "$container_dev/m143f.XXXXXX")
container_probe=/dev/${placed##*/}/a50-gles-probe
probe_pid=
cleanup() {
    if [ -n "$probe_pid" ]; then
        kill "$probe_pid" 2>/dev/null || true
        wait "$probe_pid" 2>/dev/null || true
    fi
    restore_floor
    rm -f "$placed/a50-gles-probe"
    rmdir "$placed"
}
restore_floor() {
    printf '%s\n' "$floor" > "$devfreq/min_freq"
    restored=$(cat "$devfreq/min_freq")
    printf 'restored_floor_hz=%s\n' "$restored"
    [ "$restored" = "$floor" ]
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

chmod 755 "$placed"
install -m 755 "$stage/a50-gles-probe" "$placed/a50-gles-probe"
printf 'kernel=%s uptime=%s\n' "$(uname -r)" "$(cut -d' ' -f1 /proc/uptime)"
sha256sum "$stage/a50-gles-probe"
printf 'android_state=%s\n' "$(lxc-info -n android -s -H)"
for clock in mif int g3d; do
    printf 'ccf_%s_hz=' "$clock"
    cat "/sys/kernel/debug/clk/$clock/clk_rate"
done

big= little= gpu=
for zone in /sys/class/thermal/thermal_zone*; do
    case "$(cat "$zone/type")" in
        big-thermal|BIG) big=$zone/temp;;
        little-thermal|LITTLE) little=$zone/temp;;
        g3d-thermal|gpu-thermal|GPU|G3D) gpu=$zone/temp;;
    esac
done
[ -n "$big" ] && [ -n "$little" ] && [ -n "$gpu" ]
temperature_ok() {
    big_mc=$(cat "$big")
    little_mc=$(cat "$little")
    gpu_mc=$(cat "$gpu")
    battery_dc=$(cat /sys/class/power_supply/battery/temp)
    printf 'temperature big_mc=%s little_mc=%s gpu_mc=%s battery_dc=%s\n' \
        "$big_mc" "$little_mc" "$gpu_mc" "$battery_dc"
    [ "$big_mc" -lt "$1" ] && [ "$little_mc" -lt "$1" ] && \
        [ "$gpu_mc" -lt "$2" ] && [ "$battery_dc" -lt "$3" ]
}
temperature_ok 56000 56000 400

counter=
for candidate in /sys/kernel/debug/mali*/a50_gpu_clock; do
    if [ -r "$candidate" ]; then counter=$candidate; break; fi
done
[ -n "$counter" ]

printf '%s\n' "$requested" > "$devfreq/min_freq"
[ "$(cat "$devfreq/cur_freq")" = "$requested" ]
printf 'forced_floor_hz=%s\n' "$(cat "$devfreq/min_freq")"
printf 'before_clock '; timeout -k 1 3 cat "$counter"
timeout -k 2 10 lxc-attach -n android --uid 1000 --gid 1003 -- "$container_probe" &
probe_pid=$!
sleep 1
while kill -0 "$probe_pid" 2>/dev/null; do
    temperature_ok 85000 80000 430 || { echo 'thermal cutoff'; exit 1; }
    printf 'during_clock '; timeout -k 1 3 cat "$counter"
    sleep 1
done
wait "$probe_pid"
probe_pid=
printf 'after_clock '; timeout -k 1 3 cat "$counter"
temperature_ok 85000 80000 430
cleanup
trap - EXIT
echo 'M143F_DONE'
