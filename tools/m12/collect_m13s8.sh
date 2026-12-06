#!/bin/sh
# M13.6 stock comparison (m13s8 = m13s7 + the stock-format PMU dump). No real sleep: stage A logs the CPU_OFF states,
# B2 (pm_test=core, stage 2) prints the PMU sleep-register dump where the PSCI call follows; both are saved to
# /var/log/m13/m13s8-a50slp.txt for the diff against the stock trace kernel (m13slp-stock-dump.patch).
#
#   (no stage C in this boot: the real firmware sleep is not entered)
# Every step and register block is checkpointed into the DSS log and INFORM3 is set, so after a hang a forced
# reset lands in Download mode and the runner restores stock; the last checkpoint is read on stock.
# PulseAudio is stopped first (ABOX's PM-prepare veto) and restarted on exit. USB SSH drops while asleep, so
# every line is also written (and synced) to /var/log/m13/m13s8.txt.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
LOG=/var/log/m13; mkdir -p "$LOG" 2>/dev/null; OUT=$LOG/m13s8.txt; : > "$OUT" 2>/dev/null
log() { echo "$*" | tee -a "$OUT"; sync; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP|Oops|rcu.*(stall|detected)|Hibern8|UIC.*timed? ?out' || true; }
state() { systemctl show -p SystemState --value; }
uid=$(id -u phablet)
userctl() { runuser -u phablet -- env XDG_RUNTIME_DIR="/run/user/$uid" systemctl --user "$@"; }
audio_stopped=0
restore() {
    printf 'none\n' > /sys/power/pm_test 2>/dev/null
    [ "$audio_stopped" -eq 1 ] && userctl start pulseaudio.socket pulseaudio.service
    log "M13S8_RESTORED audio=$(userctl is-active pulseaudio.service 2>/dev/null) pm_test=$(cat /sys/power/pm_test)"
}

log "M13S8_START uptime=$(up) kernel=$(uname -r)"
wait_up 120
log "M13S8_STATE state=[$(cat /sys/power/state)] mem_sleep=[$(cat /sys/power/mem_sleep)] pm_test=[$(cat /sys/power/pm_test)]"
log "M13S8_DRIVER $(dmesg | grep -a 'exynos9610-sleep' | tail -n 1)"
log "M13S8_SYSTEM state=$(state) failed=$(systemctl show -p NFailedUnits --value) online=$(cat /sys/devices/system/cpu/online)"
grep -q '\[deep\]' /sys/power/mem_sleep || { log "M13S8_ABORT deep not selected"; exit 1; }
f0=$(faults)
trap restore EXIT
trap 'exit 1' HUP INT TERM
audio_stopped=1
userctl stop pulseaudio.socket pulseaudio.service
sleep 3
log "M13S8_AUDIO pulseaudio=$(userctl is-active pulseaudio.service 2>/dev/null)"

stage() {
    level=$1
    printf '%s\n' "$level" > /sys/power/pm_test
    t0=$(up)
    printf 'mem\n' > /sys/power/state; rc=$?
    printf 'none\n' > /sys/power/pm_test
    f=$(faults); on=$(cat /sys/devices/system/cpu/online)
    log "M13S8_STAGE level=$level rc=$rc took=$(( $(up) - t0 ))s online=$on faults=$f state=$(state)"
    dmesg | grep -a -E 'PM: |exynos9610-sleep: (woke|early|entering|wakeup)|Disabling non-boot|Enabling non-boot|psci' \
        | tail -n 12 | sed 's/^/    /' | tee -a "$OUT"; sync
    [ "$rc" -eq 0 ] && [ "$on" = "0-7" ] && [ "$f" -eq "$f0" ]
}

P=/sys/module/exynos9610_sleep/parameters/stage
[ -w "$P" ] || { log "M13S8_ABORT no stage parameter"; exit 1; }
log "M13S8_A processors (cluster power-down on the last offline core)"
stage processors || { log "M13S8_STOP after A"; exit 1; }
printf '2\n' > "$P"; log "M13S8_B2 stage=$(cat "$P")"
stage core || { log "M13S8_STOP after B2"; exit 1; }
dmesg | grep -a 'A50SLP' > /var/log/m13/m13s8-a50slp.txt; sync
log "M13S8_DUMP lines=$(wc -l < /var/log/m13/m13s8-a50slp.txt) enter=$(grep -c 'A50SLP enter' /var/log/m13/m13s8-a50slp.txt) cpu_off=$(grep -c 'A50SLP cpu_off' /var/log/m13/m13s8-a50slp.txt)"
log "M13S8_AFTER online=$(cat /sys/devices/system/cpu/online) state=$(state) failed=$(systemctl show -p NFailedUnits --value) faults=$(faults)"
log "M13S8_DONE uptime=$(up)"
