#!/bin/sh
# M12.7 A: manual system suspend/resume, 10 cycles, RTC wake, automatic suspend still masked.
#  * entry conditions: /sys/power/state, mem_sleep, suspend_stats, the mask states;
#  * each cycle: rtcwake (rtc0, 12 s) then `echo mem`; after resume record the elapsed time, suspend_stats success/fail,
#    the dmesg wake line, faults, and quick subsystem probes (touch IRQ counter, display frame counter, USB, wifi ifup);
#  * also one power-key wake: suspend and let the owner press the power key (printed prompt before it);
#  * everything is tee'd to /var/log/m12/m127a.txt (persistent) because the USB-C link drops while suspended.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m12; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m127a.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops' || true; }
sstat() { cat /sys/power/suspend_stats/$1 2>/dev/null; }
probe() {
    # touch IRQ count, decon frames, USB state, wifi carrier, modem state (best effort)
    printf 'PROBE touch_irq=%s frames=%s udc=%s wlan=%s\n' \
        "$(grep -a -c mip4 /proc/interrupts 2>/dev/null || echo 0)" \
        "$(sed -n 's/.*scanned=\([0-9]*\).*/\1/p' /sys/devices/platform/148b0000.decon_f/g2b_stats 2>/dev/null)" \
        "$(cat /sys/class/udc/*/state 2>/dev/null | head -1)" \
        "$(cat /sys/class/net/wlan0/operstate 2>/dev/null)"
}
log "M127A_START uptime=$(up) kernel=$(uname -r)"
wait_up 90
log "M127A_STATE power_state=$(cat /sys/power/state 2>/dev/null) mem_sleep=$(cat /sys/power/mem_sleep 2>/dev/null)"
log "M127A_MASKS autosuspend=$(systemctl is-enabled a50-enable-autosuspend.service 2>/dev/null) sleep=$(systemctl is-enabled sleep.target 2>/dev/null)"
log "M127A_STATS before success=$(sstat success) fail=$(sstat fail) last_failed_dev=$(sstat last_failed_dev 2>/dev/null)"
log "M127A_WAKEUPS $(ls /sys/class/wakeup 2>/dev/null | wc -l) sources"
log "M127A_PROBE0 $(probe)"

i=0
while [ $i -lt 10 ]; do
    i=$((i + 1))
    s0=$(sstat success); f0=$(sstat fail); t0=$(date +%s)
    rtcwake -d rtc0 -m no -s 12 >/dev/null 2>&1
    log "M127A_SUSPEND cycle=$i"
    echo mem > /sys/power/state 2>>"$OUT"
    t1=$(date +%s)
    s1=$(sstat success); f1=$(sstat fail)
    log "M127A_RESUME cycle=$i elapsed=$((t1 - t0))s success=$s0->$s1 fail=$f0->$f1"
    dmesg | grep -a -E 'PM: (suspend|resume)|wakeup|Wakeup' | tail -2 | sed 's/^/    /' | tee -a "$OUT" >/dev/null
    log "    $(probe) faults=$(faults)"
    sleep 4
done

log "M127A_POWERKEY_NOW owner: the phone will suspend; press the power key to wake it"
s0=$(sstat success); t0=$(date +%s)
echo mem > /sys/power/state 2>>"$OUT"
t1=$(date +%s)
log "M127A_POWERKEY_RESUME elapsed=$((t1 - t0))s success=$s0->$(sstat success)"
log "M127A_FINAL success=$(sstat success) fail=$(sstat fail) faults=$(faults)"
log "M127A_DONE uptime=$(up)"
