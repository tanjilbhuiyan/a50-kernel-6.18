#!/bin/sh
# Verify the stock-derived cooling caps using thermal emulation and no workload.
set -eu
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac

out=/var/log/m13/m142j.txt
mkdir -p "${out%/*}"
: > "$out"
freq=/sys/devices/system/cpu/cpufreq
log() { printf '%s\n' "$1" | tee -a "$out"; }
abort() { log "M142J_ABORT $1"; finished=1; exit 1; }
active_zone=
finished=0

clear_emulation() {
    if [ -n "$active_zone" ]; then
        printf '0\n' > "$active_zone/emul_temp" || return 1
        active_zone=
    fi
}
cleanup() {
    clear_emulation || log 'M142J_ABORT failed to clear temperature emulation'
    if [ "$finished" = 0 ]; then log 'M142J_ABORT collector stopped'; fi
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

find_zone() {
    for zone in /sys/class/thermal/thermal_zone*; do
        if [ "$(cat "$zone/type")" = "$1" ]; then
            printf '%s\n' "$zone"
            return
        fi
    done
    return 1
}
find_bound_cooling() {
    for link in "$1"/cdev[0-9]*; do
        if [ -L "$link" ] && [ -r "$link/type" ] && [ "$(cat "$link/type")" = "$2" ]; then
            printf '%s\n' "$link"
            return
        fi
    done
    return 1
}
wait_cap() {
    for attempt in 1 2 3 4 5 6 7 8 9 10; do
        limit=$(cat "$1/scaling_max_freq")
        state=$(cat "$2/cur_state")
        if [ "$limit" = "$3" ] && [ "$state" = "$4" ]; then return; fi
        sleep 0.5
    done
    abort "${1##*/} expected limit=$3 state=$4, got limit=$limit state=$state"
}
probe_cap() {
    zone=$1 policy=$2 cooling=$3 target=$4 limit_expected=$5 state_expected=$6
    actual=$(cat "$zone/temp")
    case "$actual" in ''|*[!0-9]*) abort "invalid CPU temperature $actual" ;; esac
    [ "$actual" -gt 0 ] && [ "$actual" -lt "$target" ] || abort "cannot raise temperature from $actual to $target"
    active_zone=$zone
    printf '%s\n' "$target" > "$zone/emul_temp"
    wait_cap "$policy" "$cooling" "$limit_expected" "$state_expected"
    log "M142J_CAP ${policy##*/} emulated_mc=$target max_khz=$limit_expected state=$state_expected"
    clear_emulation || abort 'could not clear emulation'
    wait_cap "$policy" "$cooling" "$(cat "$policy/cpuinfo_max_freq")" 0
    log "M142J_RELEASE ${policy##*/} actual_mc=$(cat "$zone/temp")"
}

while [ "$(cut -d. -f1 /proc/uptime)" -lt 120 ]; do sleep 2; done
big=$(find_zone big-thermal) || abort 'no big thermal zone'
little=$(find_zone little-thermal) || abort 'no little thermal zone'
big_cooling=$(find_bound_cooling "$big" cpufreq-cpu4) || abort 'no A73 cooling binding'
little_cooling=$(find_bound_cooling "$little" cpufreq-cpu0) || abort 'no A53 cooling binding'
for policy in "$freq/policy0" "$freq/policy4"; do
    [ "$(cat "$policy/scaling_governor")" = schedutil ] || abort 'schedutil is not active'
done
probe_cap "$big" "$freq/policy4" "$big_cooling" 81000 2080000 3
probe_cap "$little" "$freq/policy0" "$little_cooling" 82000 1326000 4
probe_cap "$little" "$freq/policy0" "$little_cooling" 92000 1053000 7
probe_cap "$little" "$freq/policy0" "$little_cooling" 97000 702000 10
probe_cap "$little" "$freq/policy0" "$little_cooling" 102000 403000 12
finished=1
log 'M142J_DONE all five cooling caps and releases verified with emulated temperatures'
