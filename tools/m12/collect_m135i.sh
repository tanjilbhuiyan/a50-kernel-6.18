#!/bin/sh
# Observe C2 and C3 from boot without changing any idle or sleep setting.
set -eu
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac

out=/var/log/m13/m135i.txt
mkdir -p "${out%/*}"
exec 3> "$out"
params=/sys/module/exynos_pmu/parameters
cpu_root=/sys/devices/system/cpu
up() { cut -d. -f1 /proc/uptime; }
log() { printf '%s\n' "$1"; printf '%s\n' "$1" >&3; }

snapshot() {
    log "M135I_C3 t=$(up) ok=$(cat "$params/cpd_cl1_success") rejected=$(cat "$params/cpd_cl1_rejected") us=$(cat "$params/cpd_cl1_request_us")"
    for cpu in 0 1 2 3 4 5 6 7; do
        state=$cpu_root/cpu$cpu/cpuidle/state1
        log "M135I_C2 cpu=$cpu entries=$(cat "$state/usage") us=$(cat "$state/time") rejected=$(cat "$state/rejected")"
    done
}

test ! -e "$params/cpd_cl1" || { log 'M135I_ABORT writable C3 switch still present'; exit 1; }
log "M135I_START t=$(up) driver=$(cat "$cpu_root/cpuidle/current_driver") governor=$(cat "$cpu_root/cpuidle/current_governor") broadcast=$(cat /sys/devices/system/clockevents/broadcast/current_device)"
snapshot
while [ "$(up)" -lt 850 ]; do
    sleep 30
    snapshot
done
log "M135I_SYSTEM online=$(cat "$cpu_root/online") state=$(systemctl is-system-running) failed=$(systemctl --failed --no-legend --plain | wc -l) usb=$(cat /sys/class/udc/*/state) userdata=$(findmnt -no OPTIONS /userdata | cut -d, -f1)"
faults=$(dmesg | grep -acEi 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard lockup|Oops|RCU stall|UIC error|I2C bus is busy' || true)
log "M135I_DONE t=$(up) faults=$faults"
