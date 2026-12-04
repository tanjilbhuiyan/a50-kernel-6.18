#!/bin/sh
# M13.2 first pass: PMU driver binding + 10 suspend-to-idle (s2idle) cycles with a *timer* wake (no RTC device yet).
# Every cycle: record the elapsed time, suspend_stats, the PM: suspend/resume lines and any wakeup source; after the
# cycles, probe display, touch, keys, UFS, USB, Wi-Fi, Bluetooth, modem and audio. Output also in /var/log/m13/.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m13a.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
sstat() { cat /sys/power/suspend_stats/$1 2>/dev/null; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops' || true; }
probe() {
    printf 'PROBE frames=%s touch_irq=%s udc=%s wlan=%s bt=%s audio=%s modem=%s\n' \
        "$(sed -n 's/.*scanned=\([0-9]*\).*/\1/p' /sys/devices/platform/148b0000.decon_f/g2b_stats 2>/dev/null)" \
        "$(grep -a -c mip4 /proc/interrupts 2>/dev/null || echo 0)" \
        "$(cat /sys/class/udc/*/state 2>/dev/null | head -1)" \
        "$(cat /sys/class/net/wlan0/operstate 2>/dev/null)" \
        "$(systemctl is-active bluetooth 2>/dev/null)" \
        "$(ls /dev/snd/pcmC*D*p 2>/dev/null | wc -l)" \
        "$(timeout 8 gdbus call --system --dest org.ofono --object-path / --method org.ofono.Manager.GetModems 2>/dev/null | grep -c objectpath)"
}
log "M13A_START uptime=$(up) kernel=$(uname -r)"
wait_up 90
log "M13A_PMU driver_dir=$(ls /sys/bus/platform/drivers/exynos-pmu/ 2>/dev/null | tr '\n' ' ')"
log "M13A_PMU_WARN $(dmesg | grep -a -c 'PMU window is not mapped')"
log "M13A_POWER state=$(cat /sys/power/state 2>/dev/null) mem_sleep=$(cat /sys/power/mem_sleep 2>/dev/null)"
log "M13A_STATS before success=$(sstat success) fail=$(sstat fail) last_failed_dev=$(sstat last_failed_dev 2>/dev/null)"
log "M13A_PROBE0 $(probe)"
i=0
while [ $i -lt 10 ]; do
    i=$((i + 1))
    s0=$(sstat success); f0=$(sstat fail); t0=$(date +%s)
    sleep 6 &
    log "M13A_SUSPEND cycle=$i"
    ( echo mem > /sys/power/state ) >>"$OUT" 2>&1
    t1=$(date +%s)
    log "M13A_RESUME cycle=$i elapsed=$((t1 - t0))s success=$s0->$(sstat success) fail=$f0->$(sstat fail)"
    dmesg | grep -a -E 'PM: suspend (entry|exit)|PM: Suspended|wakeup' | tail -2 | sed 's/^/    /' | tee -a "$OUT"
    [ $((i % 3)) -eq 0 ] && log "    $(probe)"
    sleep 4
done
log "M13A_END"
log "M13A_STATS after success=$(sstat success) fail=$(sstat fail) last_failed_dev=$(sstat last_failed_dev 2>/dev/null) last_failed_step=$(sstat last_failed_step 2>/dev/null)"
log "M13A_PROBE1 $(probe)"
log "M13A_SYSTEM systemd=$(systemctl is-system-running 2>/dev/null) failed=$(systemctl --failed --no-legend --plain 2>/dev/null | wc -l)"
log "faults=$(faults)"
log "M13A_DONE uptime=$(up)"
