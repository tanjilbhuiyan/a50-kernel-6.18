#!/bin/sh
# M14.2 m142d (read-only diagnostic): the ACPM framework header, channel table and (if inside already-read SRAM pages)
# plugin table that the TEST ONLY probe logging printed at boot. No ACPM DVFS request: armed_mask stays 0.
set -u
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
out=/var/log/m13/m142d.txt; mkdir -p /var/log/m13; : > "$out"
log() { printf '%s\n' "$*" | tee -a "$out"; sync; }
up() { cut -d. -f1 /proc/uptime; }
while [ "$(up)" -lt 90 ]; do sleep 2; done
log "M142D_START uptime=$(up) kernel=$(uname -r)"
log "M142D_GATE armed_mask=$(cat /sys/module/clk_acpm/parameters/armed_mask)"
dmesg | grep -a -E 'A50ACPM|acpm-clk|Timeout!' | sed 's/^/    /' | tee -a "$out"
log "M142D_LINES framework=$(dmesg | grep -a -c 'A50ACPM framework') chans=$(dmesg | grep -a -c 'A50ACPM chan\[') plugins=$(dmesg | grep -a -c 'A50ACPM plugin')"
for p in /sys/devices/system/cpu/cpufreq/policy0 /sys/devices/system/cpu/cpufreq/policy4; do
    log "M142D_POLICY $(basename "$p") cur=$(cat "$p/scaling_cur_freq" 2>/dev/null) gov=$(cat "$p/scaling_governor" 2>/dev/null)"
done
log "M142D_SYSTEM online=$(cat /sys/devices/system/cpu/online) state=$(systemctl is-system-running) failed=$(systemctl show -p NFailedUnits --value)"
log "M142D_DONE uptime=$(up)"
