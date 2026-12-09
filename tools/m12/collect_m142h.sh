#!/bin/sh
# Exercise each schedutil policy with a single short, pinned userspace load.
set -eu
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac

out=/var/log/m13/m142h.txt
mkdir -p "${out%/*}"
: > "$out"
freq=/sys/devices/system/cpu/cpufreq
up() { cut -d. -f1 /proc/uptime; }
log() { printf '%s\n' "$1" | tee -a "$out"; }
worker=
finished=0
cleanup() {
    if [ -n "$worker" ]; then
        kill "$worker" 2>/dev/null || true
        wait "$worker" 2>/dev/null || true
    fi
    if [ "$finished" = 0 ]; then log 'M142H_ABORT collector stopped unexpectedly'; fi
}
abort() { log "M142H_ABORT $1"; finished=1; exit 1; }
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

big_temp=
little_temp=
for zone in /sys/class/thermal/thermal_zone*; do
    case "$(cat "$zone/type")" in
        big-thermal) big_temp=$zone/temp ;;
        little-thermal) little_temp=$zone/temp ;;
    esac
done
check_temps() {
    read -r big < "$big_temp" || abort 'cannot read big temperature'
    read -r little < "$little_temp" || abort 'cannot read little temperature'
    # Stop at stock's first warm switch-on trip. Cooling is tested separately.
    for temp in "$big" "$little"; do
        case "$temp" in ''|*[!0-9]*) abort "invalid temperature $temp" ;; esac
        [ "$temp" -gt 0 ] && [ "$temp" -lt 63000 ] || abort "CPU temperature big=$big little=$little"
    done
}

time_at() {
    awk -v rate="$2" '$1 == rate { print $2; found=1; exit } END { if (!found) exit 1 }' "$1/stats/time_in_state"
}
policy_check() {
    policy=$1
    [ "$(cat "$policy/scaling_driver")" = cpufreq-dt ] || abort "unexpected driver on $policy"
    [ "$(cat "$policy/scaling_governor")" = schedutil ] || abort "unexpected governor on $policy"
    [ "$(cat "$policy/scaling_min_freq")" = "$2" ] || abort "unexpected minimum on $policy"
    [ "$(cat "$policy/scaling_max_freq")" = "$3" ] || abort "unexpected maximum on $policy"
    log "M142H_POLICY ${policy##*/} driver=cpufreq-dt governor=schedutil min=$2 max=$3 cpus=$(cat "$policy/related_cpus")"
}

load_policy() {
    policy=$1
    cpu=$2
    maximum=$3
    check_temps
    before=$(time_at "$policy" "$maximum")
    peak=0
    timeout 7 taskset -c "$cpu" sh -c 'while :; do :; done' &
    worker=$!
    for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
        sleep 0.5
        check_temps
        read -r current < "$policy/scaling_cur_freq"
        if [ "$current" -gt "$peak" ]; then peak=$current; fi
    done
    rc=0
    wait "$worker" || rc=$?
    worker=
    [ "$rc" = 124 ] || abort "pinned load on CPU$cpu exited with $rc"
    check_temps
    after=$(time_at "$policy" "$maximum")
    log "M142H_LOAD ${policy##*/} worker_cpu=$cpu peak_khz=$peak max_ticks=$((after - before)) big_mc=$big little_mc=$little"
    [ "$peak" -eq "$maximum" ] && [ "$after" -gt "$before" ] || abort "${policy##*/} did not hold maximum"
}

while [ "$(up)" -lt 120 ]; do sleep 2; done
[ ! -e /sys/module/clk_acpm/parameters/armed_mask ] || abort 'test gate still present'
dmesg | grep -aqE "'exynos9610_acpm_fvp\.fw'.*(is_attached=1|already attached)" || abort 'FVP attach missing'
[ -n "$big_temp" ] && [ -n "$little_temp" ] || abort 'CPU temperature zones unavailable'
policy_check "$freq/policy0" 403000 1742000
policy_check "$freq/policy4" 936000 2314000
load_policy "$freq/policy0" 1 1742000
load_policy "$freq/policy4" 5 2314000

idle0=$(time_at "$freq/policy0" 403000)
idle4=$(time_at "$freq/policy4" 936000)
sleep 25
idle0=$(( $(time_at "$freq/policy0" 403000) - idle0 ))
idle4=$(( $(time_at "$freq/policy4" 936000) - idle4 ))
log "M142H_IDLE window_s=25 policy0_min_ticks=$idle0 policy4_min_ticks=$idle4 cur_khz=$(cat "$freq/policy0/scaling_cur_freq"),$(cat "$freq/policy4/scaling_cur_freq")"
[ "$idle0" -gt 0 ] && [ "$idle4" -gt 0 ] || abort 'one policy did not reach minimum after load'

errors=$(dmesg | grep -acE 'Timeout! ch:0 |acpm-clk: .*rejected rate|ACPM clocks unavailable' || true)
faults=$(dmesg | grep -acE 'Unable to handle kernel|Internal error:|Kernel panic|hard LOCKUP|soft lockup' || true)
state=$(systemctl is-system-running || true)
online=$(cat /sys/devices/system/cpu/online)
log "M142H_SYSTEM uptime=$(up) state=$state online=$online acpm_errors=$errors faults=$faults"
[ "$errors" -eq 0 ] && [ "$faults" -eq 0 ] && [ "$state" = running ] && [ "$online" = 0-7 ] || abort 'runtime check failed'
finished=1
log 'M142H_DONE schedutil load and idle checks passed'
