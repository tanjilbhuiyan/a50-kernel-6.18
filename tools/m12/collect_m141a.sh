#!/bin/sh
# M14.1 step 1 (read-only) on the validated M13.5 interim image (m141a = m135i BOOT/DT). No ACPM request is sent
# (stock never uses ACPM FREQ_GET; cal_dfs_get_rate reads the CMU). Records:
#   - the 6.18 DVFS view (cpufreq/devfreq/GPU, same script as on stock) and the full clk_summary (boot rates),
#   - a read-only copy of APM SRAM (0x02039000, 0x15000 bytes) through /dev/mem for the offline fvmap parse.
# Text goes to /var/log/m13/m141a.txt (collected by chain.sh); the SRAM copy stays on userdata in /var/log/m14/
# (fetched privately afterwards, never published raw).
set -u
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
out=/var/log/m13/m141a.txt; mkdir -p /var/log/m13 /var/log/m14; : > "$out"
log() { printf '%s\n' "$*" | tee -a "$out"; sync; }
up() { cut -d. -f1 /proc/uptime; }
while [ "$(up)" -lt 90 ]; do sleep 2; done
log "M141A_START uptime=$(up) kernel=$(uname -r)"
mountpoint -q /sys/kernel/debug || mount -t debugfs debugfs /sys/kernel/debug
log "M141A_DEBUGFS $(mountpoint /sys/kernel/debug)"
cat >> "$out" <<'HDR'
==== DVFS VIEW ====
HDR
sh -s >> "$out" 2>&1 <<'DVFSEOF'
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
DVFSEOF
printf '==== CLK_SUMMARY ====\n' >> "$out"
cat /sys/kernel/debug/clk/clk_summary >> "$out" 2>&1
printf '==== END ====\n' >> "$out"; sync
log "M141A_CLK lines=$(wc -l < /sys/kernel/debug/clk/clk_summary 2>/dev/null)"
python3 -I - <<'PY' >> "$out" 2>&1
import hashlib, mmap, os
base, size = 0x2039000, 0x15000
fd = os.open('/dev/mem', os.O_RDONLY | os.O_SYNC)
m = mmap.mmap(fd, size, mmap.MAP_SHARED, mmap.PROT_READ, offset=base)
data = bytearray()
for off in range(0, size, 4):          # 32-bit reads only (device memory)
    data += m[off:off + 4]
open('/var/log/m14/m141a-apm-sram.bin', 'wb').write(data)
print('M141A_SRAM bytes=%d sha256=%s' % (len(data), hashlib.sha256(data).hexdigest()))
PY
sync
log "M141A_SYSTEM online=$(cat /sys/devices/system/cpu/online) state=$(systemctl is-system-running) failed=$(systemctl show -p NFailedUnits --value)"
log "M141A_DONE uptime=$(up)"
