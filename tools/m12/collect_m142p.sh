#!/bin/sh
# M14.2 EM validation: the FVMap-derived OPP microvolt/microwatt + CONFIG_ENERGY_MODEL, with the verified
# step_wise cooling baseline unchanged. Checks the policies, the registered energy model, the cooling maps,
# one short schedutil load per cluster (max reached), the idle minima, and the M13 idle counters.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m142p.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
pol() { printf '%s %s' "$(cat /sys/devices/system/cpu/cpufreq/policy$1/scaling_governor)" \
    "$(cat /sys/devices/system/cpu/cpufreq/policy$1/scaling_min_freq)-$(cat /sys/devices/system/cpu/cpufreq/policy$1/scaling_max_freq)"; }
ticks() { awk -v r="$2" '$1==r{print $2}' /sys/devices/system/cpu/cpufreq/policy$1/stats/time_in_state 2>/dev/null; }
em() {
    ls -d /sys/kernel/debug/energy_model/pd* 2>/dev/null | while read -r pd; do
        printf 'PD %s cpus=%s states=%s\n' "$(basename "$pd")" "$(cat "$pd/cpus" 2>/dev/null)" \
            "$(cat "$pd/nr_perf_states" 2>/dev/null)"
        for ps in "$pd"/ps:*; do
            [ -d "$ps" ] && printf '  %s freq=%s power=%s cap=%s cost=%s\n' "$(basename "$ps")" \
                "$(cat "$ps/frequency" 2>/dev/null)" "$(cat "$ps/power" 2>/dev/null)" \
                "$(cat "$ps/cap" 2>/dev/null)" "$(cat "$ps/cost" 2>/dev/null)"
        done
    done
}
log "M142P_START uptime=$(up) kernel=$(uname -r)"
i=0; while [ "$(systemctl is-system-running 2>/dev/null)" != running ] && [ $i -lt 60 ]; do sleep 2; i=$((i + 1)); done
log "M142P_POLICY0 $(pol 0)"; log "M142P_POLICY4 $(pol 4)"
log "M142P_EM"
em | tee -a "$OUT"
log "M142P_COOLING"
for z in /sys/class/thermal/thermal_zone*; do
    t=$(cat "$z/type" 2>/dev/null); [ -z "$t" ] && continue
    for c in "$z"/cdev*; do
        [ -e "$c" ] && printf '  %s %s type=%s state=%s\n' "$t" "$(basename "$c")" \
            "$(cat "$c/type" 2>/dev/null)" "$(cat "$c/cur_state" 2>/dev/null)" | tee -a "$OUT"
    done
done
log "M142P_IDLE_BEFORE c2=$(for c in 0 4; do printf '%s ' "$(cat /sys/devices/system/cpu/cpu$c/cpuidle/state1/usage 2>/dev/null)"; done) c3=$(cat /sys/module/exynos_pmu/parameters/cpd_cl1_success 2>/dev/null)"
# one short load per cluster
for pair in "1 0 1742000" "5 4 2314000"; do
    set -- $pair; cpu=$1; policy=$2; target=$3
    before=$(ticks "$policy" "$target"); t0=$(up)
    taskset -c "$cpu" timeout 7 sh -c 'while :; do :; done' 2>/dev/null
    delta=$(($(ticks "$policy" "$target") - before))
    log "M142P_LOAD policy$policy cpu=$cpu target_khz=$target max_ticks=$delta elapsed=$(($(up) - t0))s"
done
sleep 20
for policy in 0 4; do
    min=$(cat /sys/devices/system/cpu/cpufreq/policy$policy/cpuinfo_min_freq)
    log "M142P_IDLE policy$policy min_khz=$min min_ticks=$(ticks "$policy" "$min") cur=$(cat /sys/devices/system/cpu/cpufreq/policy$policy/scaling_cur_freq)"
done
log "M142P_IDLE_AFTER c2=$(for c in 0 4; do printf '%s ' "$(cat /sys/devices/system/cpu/cpu$c/cpuidle/state1/usage 2>/dev/null)"; done)"
log "M142P_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
log "faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops')"
log "M142P_DONE uptime=$(up)"
