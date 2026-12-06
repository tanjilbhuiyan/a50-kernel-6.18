#!/bin/sh
# A73-only cluster idle trial. Run detached, pinned to a LITTLE CPU.
set -eu
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1 ;; esac
params=/sys/module/exynos_pmu/parameters
enable=$params/cpd_cl1

up() {
    read -r uptime rest < /proc/uptime
    printf '%s\n' "${uptime%%.*}"
}

snapshot() {
    printf 'M13C3 uptime=%s enabled=%s success=%s rejected=%s request_us=%s\n' \
        "$(up)" "$(cat "$enable")" "$(cat "$params/cpd_cl1_success")" \
        "$(cat "$params/cpd_cl1_rejected")" "$(cat "$params/cpd_cl1_request_us")"
    for cpu in 4 5 6 7; do
        state=/sys/devices/system/cpu/cpu$cpu/cpuidle/state1
        printf 'cpu=%s usage=%s time=%s rejected=%s\n' "$cpu" \
            "$(cat "$state/usage")" "$(cat "$state/time")" "$(cat "$state/rejected")"
    done
}

disable() { printf '0\n' > "$enable"; }

[ "$(cat "$enable")" = N ]
test -w "$enable"
while [ "$(systemctl is-system-running)" != running ]; do
    [ "$(up)" -lt 220 ]
    sleep 2
done
[ "$(up)" -lt 220 ]
trap disable EXIT
trap 'exit 1' HUP INT TERM
systemctl show -p SystemState -p NFailedUnits -p NJobs
snapshot
printf '1\n' > "$enable"
for delay in 20 40 60 120; do
    sleep "$delay"
    snapshot
done
disable
snapshot
systemctl show -p SystemState -p NFailedUnits -p NJobs
findmnt -no TARGET,OPTIONS /userdata
cat /sys/class/udc/*/state
printf 'M13C3_DONE uptime=%s\n' "$(up)"
