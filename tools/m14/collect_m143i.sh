#!/bin/sh
# M14.4 sustained soak: automatic GPU/bus scaling under a continuous GLES workload for ~10 minutes.
# Stages the probes in the Android container (as run_graphics_probes.sh), loops the GLES pbuffer probe, and samples
# temperatures, GPU/MIF frequencies and utilisation every 10 s. Reports the plateau, transitions and any fault.
set -eu
export LC_ALL=C
stage=${1:?usage: collect_m143i.sh STAGED_DIR}
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m143i.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
snap() {
    gz=$(mktemp); tz=$(mktemp)
    for z in /sys/class/thermal/thermal_zone*; do
        case "$(cat "$z/type" 2>/dev/null)" in
            big-thermal) cat "$z/temp" > "$tz";;
            g3d-thermal) cat "$z/temp" > "$gz";;
        esac
    done
    printf 'T=%s big=%s g3d=%s gpu=%s mif=%s util=%s\n' "$(cut -d. -f1 /proc/uptime)" \
        "$(cat "$tz" 2>/dev/null)" "$(cat "$gz" 2>/dev/null)" \
        "$(cat /sys/class/devfreq/11500000.mali/cur_freq 2>/dev/null)" \
        "$(cat /sys/class/devfreq/bus-mif/cur_freq 2>/dev/null)" \
        "$(cat /sys/devices/platform/11500000.mali/utilisation 2>/dev/null)" | tee -a "$OUT"
    rm -f "$gz" "$tz"
}
i=0; while [ "$(systemctl is-system-running 2>/dev/null)" != running ] && [ $i -lt 60 ]; do sleep 2; i=$((i + 1)); done
pid=$(lxc-info -n android -p -H)
case "$pid" in ''|*[!0-9]*) log "SOAK_ABORT no android container"; exit 1;; esac
dev=/proc/$pid/root/dev
dir=$(mktemp -d /run/a50-m143i.XXXXXX); name=${dir##*/}
mkdir -m 755 "$dev/$name"
trap 'rm -f "$dev/$name/a50-gles-probe"; rmdir "$dev/$name" 2>/dev/null; rm -f "$dir/a50-gles-probe"; rmdir "$dir" 2>/dev/null' EXIT
install -m 755 "$stage/a50-gles-probe" "$dev/$name/a50-gles-probe"
log "SOAK_START uptime=$(cut -d. -f1 /proc/uptime) kernel=$(uname -r) thermal_start=$(for z in /sys/class/thermal/thermal_zone*; do case "$(cat $z/type 2>/dev/null)" in big-thermal|g3d-thermal) printf '%s=%s ' "$(cat $z/type)" "$(cat $z/temp)";; esac; done)"
snap
# continuous workload: 90 probe runs of ~3 s each, overlapping sampling every 10 s
n=0
while [ $n -lt 90 ]; do
    n=$((n + 1))
    timeout -k 2 20 lxc-attach -n android --uid 1000 --gid 1003 -- "/dev/$name/a50-gles-probe" >/dev/null 2>&1 || true
    if [ $((n % 3)) -eq 0 ]; then snap; fi
done
snap
log "SOAK_TRANSITIONS"
for d in 11500000.mali bus-mif; do
    log "  $d governor=$(cat /sys/class/devfreq/$d/governor) cur=$(cat /sys/class/devfreq/$d/cur_freq)"
    grep "Total transition" /sys/class/devfreq/$d/trans_stat | sed 's/^/    /' | tee -a "$OUT"
done
log "SOAK_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
log "faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops|SysMMU.*fault|kbase.*fault')"
log "SOAK_DONE uptime=$(cut -d. -f1 /proc/uptime)"
