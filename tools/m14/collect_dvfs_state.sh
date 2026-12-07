#!/bin/sh
# M14.1 (read-only): DVFS state of the running kernel (stock 4.14 or 6.18). Prints cpufreq policies, devfreq devices,
# GPU (mali) DVFS files, clk rates of interest and, if debugfs is mounted, the Samsung vclk (cal-if) tables.
# Only reads files; never writes. Usage on the phone: sh collect_dvfs_state.sh > out.txt
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
show() { [ -r "$1" ] && printf '%s = %s\n' "$1" "$(tr '\n' ' ' < "$1" 2>/dev/null | cut -c1-600)"; }
echo "== kernel $(uname -r)"
echo "== cpufreq"
for p in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$p" ] || continue
    for f in related_cpus scaling_driver scaling_governor scaling_available_governors cpuinfo_min_freq cpuinfo_max_freq \
             scaling_min_freq scaling_max_freq scaling_cur_freq cpuinfo_transition_latency scaling_available_frequencies \
             stats/time_in_state; do show "$p/$f"; done
done
[ -d /sys/devices/system/cpu/cpufreq ] || echo "no cpufreq"
echo "== devfreq"
for d in /sys/class/devfreq/*; do
    [ -e "$d" ] || { echo "no devfreq"; break; }
    echo "-- $(readlink -f "$d")"
    for f in name governor available_governors available_frequencies cur_freq min_freq max_freq target_freq polling_interval; do show "$d/$f"; done
done
echo "== gpu"
for g in /sys/devices/platform/*.mali; do
    [ -d "$g" ] || continue
    echo "-- $g"
    for f in dvfs_table dvfs_governor dvfs_period dvfs_min_lock dvfs_max_lock highspeed_clock asv_table time_in_state; do show "$g/$f"; done
done
echo "== clk_summary (cpu/mif/int/g3d/dsu lines)"
[ -r /sys/kernel/debug/clk/clk_summary ] && grep -i -E 'cpucl|mif|int|g3d|dpu|disp|aud|cam|pll' /sys/kernel/debug/clk/clk_summary | head -80
echo "== vclk (cal-if debugfs)"
if [ -d /sys/kernel/debug/vclk ]; then
    show /sys/kernel/debug/vclk/dvfs_domain
    for v in /sys/kernel/debug/vclk/*/; do
        case "$(basename "$v")" in dvfs_*|*cpucl*|*mif*|*int*|*g3d*|*cam*|*disp*|*aud*|*cp*) ;; *) continue;; esac
        echo "-- $v"; show "$v/vclk_id"; show "$v/vclk_rate"; [ -r "$v/vclk_table" ] && cat "$v/vclk_table"
    done
else
    echo "no /sys/kernel/debug/vclk"
fi
