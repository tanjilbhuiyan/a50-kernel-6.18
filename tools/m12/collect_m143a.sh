#!/bin/sh
# M14.3 GPU devfreq: the Mali device must expose an OPP-driven devfreq device backed by the ACPM G3D clock
# (FVMap table 260..1053 MHz). Samples the frequency while the running UI uses the GPU, lists every devfreq
# device, and reports kbase/SysMMU errors. Read-only apart from the normal UI activity.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m143a.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
log "M143A_START uptime=$(up) kernel=$(uname -r)"
i=0; while [ "$(systemctl is-system-running 2>/dev/null)" != running ] && [ $i -lt 60 ]; do sleep 2; i=$((i + 1)); done
log "M143A_DEVFREQ"
for d in /sys/class/devfreq/*; do
    [ -e "$d" ] || continue
    n=$(cat "$d/name" 2>/dev/null)
    printf '  %-28s gov=%-14s cur=%-10s min=%-10s max=%-10s avail=%s\n' "$n" \
        "$(cat "$d/governor" 2>/dev/null)" "$(cat "$d/cur_freq" 2>/dev/null)" \
        "$(cat "$d/min_freq" 2>/dev/null)" "$(cat "$d/max_freq" 2>/dev/null)" \
        "$(cat "$d/available_frequencies" 2>/dev/null | head -c 120)" | tee -a "$OUT"
done
mali=$(ls -d /sys/class/devfreq/*11500000* 2>/dev/null | head -1)
log "M143A_MALI dev=$mali name=$(cat "$mali/name" 2>/dev/null) gov=$(cat "$mali/governor" 2>/dev/null)"
log "M143A_WINDOW (UI running, GPU frequency should leave the minimum)"
n=0
while [ $n -lt 20 ]; do
    n=$((n + 1))
    printf 'T=%s mali_cur=%s mali_min=%s mali_max=%s gpu_temp=%s\n' "$(up)" \
        "$(cat "$mali/cur_freq" 2>/dev/null)" "$(cat "$mali/min_freq" 2>/dev/null)" \
        "$(cat "$mali/max_freq" 2>/dev/null)" "$(cat /sys/class/thermal/thermal_zone2/temp 2>/dev/null)" | tee -a "$OUT"
    sleep 3
done
log "M143A_DMESG"
dmesg | grep -a -i -E "mali|kbase|SysMMU|sysmmu" | tail -12 | sed 's/^/    /' | tee -a "$OUT"
log "M143A_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
log "faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops')"
log "M143A_DONE uptime=$(up)"
