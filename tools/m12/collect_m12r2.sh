#!/bin/sh
# M12.1 R2: containment boot for ADR-0013 (A + D + E) on the m12r2 images = R1 + SysMMU fault-storm containment (E:
# past 1000 faults/s the SysMMU fault IRQ is disabled with the fault left pending, so the master stalls).
#
# Silent by construction: the sink is muted (volume 0) before any stream starts. Order: A-path first on a healthy DSP,
# the deliberate fault storm next, the re-arm check last.
#
#   1. A-path: force a stop timeout (hook), then CLOSE the stream for real by suspending the sink (R1b showed that
#      unloading module-sine does not close the HAL's ALSA stream) -> "keeping the IOMMU mapping"; resume + new stream
#      -> "cleared the mapping kept after a stop timeout".
#   2. Storm: unmap the live RDMA rings (hook) -> one "fault storm" line, the SysMMU IRQ count stops rising, no lockup,
#      no panic, shell alive for 90 s.
#   3. Re-arm: suspend the sink (ABOX/SysMMU power down), resume -> "fault IRQ re-armed" (a new storm is contained again).
# Started detached by run_m12r2.sh; output /run/m12r2-live.txt.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
mask() { sed -E 's/[0-9]{10,}/<digits>/g'; }
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1 | mask; printf 'RC=%s\n' "$?"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c 'PAGE FAULT' || true; }
storms() { dmesg | grep -a -c 'fault storm' || true; }
lockups() { dmesg | grep -a -c -E 'soft lockup|hard LOCKUP|Kernel panic' || true; }
sysmmu_irqs() { grep -a sysmmu /proc/interrupts | awk '{s=0; for(i=2;i<=9;i++) s+=$i; print $NF"="s}' | tr '\n' ' '; }
UENV="XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus"
pa() { timeout 15 runuser -u phablet -- env $UENV "$@" 2>&1; }
sine_start() { pa pactl load-module module-sine sink=sink.primary-out frequency=440; }
sine_stop() { [ -n "$1" ] && pa pactl unload-module "$1"; }
sink_suspend() { pa pactl suspend-sink sink.primary-out "$1"; }
rdma_id() { dmesg | grep -a -o 'abox_rdma_trigger\[[0-9]*\](1)' | tail -n 1 | sed -E 's/.*\[([0-9]+)\]\(1\)/\1/'; }
h1=$(sha256sum /dev/sda3 2>/dev/null | cut -d' ' -f1)

printf 'M12R2_START uptime=%s\n' "$(up)"
wait_up 200
capture cat /proc/uptime
printf '\nM12R2_CONSOLES\n'
capture cat /proc/consoles
printf '\nM12R2_CMDLINE\n'
tr ' ' '\n' < /proc/cmdline | grep -E '^(console|systemd\.mask|loglevel|ignore_loglevel)' | sort
printf '\nM12R2_PRE\n'
capture systemctl show -p SystemState -p NFailedUnits
capture sh -c 'ls -l /sys/kernel/debug/abox/test 2>&1'
capture sh -c "grep -a sysmmu /proc/interrupts"
printf 'faults=%s storms=%s lockups=%s\n' "$(faults)" "$(storms)" "$(lockups)"
v=$(amixer -c 0 cget "name=TFA Calibration" 2>/dev/null | sed -n 's/^ *: values=//p')
[ -n "$v" ] && [ -s /run/m12r2-expect ] && [ "$v" = "$(cat /run/m12r2-expect)" ] && echo "M12R2_CALIBRATION matches the stock record (value not printed)" || echo "M12R2_CALIBRATION DIFFERS or unreadable"

printf '\nM12R2_MUTE\n'
pa pactl set-sink-mute sink.primary-out 1
pa pactl set-sink-volume sink.primary-out 0
pa pactl list short sinks | head -n 3

# ---------------------------------------------------------------- 1. A-path (ADR-0013 A)
printf '\nM12R2_A_START uptime=%s\n' "$(up)"
m=$(sine_start); echo "sine_module=$m"; sleep 2
id=$(rdma_id); echo "rdma_id=$id"
if [ -n "$id" ]; then
    for c in 0 1 2 3; do echo "stoptimeout $c" > /sys/kernel/debug/abox/test; done
    printf 'M12R2_A_CLOSE uptime=%s (suspend the sink: the stream closes, the stop "times out", the mapping stays)\n' "$(up)"
    sine_stop "$m"; sleep 1
    sink_suspend 1; sleep 4
    capture sh -c "dmesg | grep -a -E 'TEST: RDMA|RDMA did not stop|keeping the IOMMU mapping|RDMA disable timeout|hw_free' | tail -n 8"
    printf 'faults=%s\n' "$(faults)"
    printf 'M12R2_A_REOPEN uptime=%s\n' "$(up)"
    sink_suspend 0; sleep 1
    m=$(sine_start); echo "sine_module=$m"; sleep 3
    capture sh -c "dmesg | grep -a -E 'cleared the mapping kept after a stop timeout|dropped the mapping kept|still running after a stop timeout' | tail -n 3"
    printf 'faults=%s\n' "$(faults)"
    keep=$(dmesg | grep -a -c 'keeping the IOMMU mapping')
    clr=$(dmesg | grep -a -c -E 'cleared the mapping kept|dropped the mapping kept')
    echo "M12R2_A_RESULT keep_lines=$keep clear_lines=$clr faults=$(faults)"
else
    echo "M12R2_A_SKIP no rdma id seen"
fi

# ---------------------------------------------------------------- 2. storm (ADR-0013 E)
printf '\nM12R2_STORM_START uptime=%s\n' "$(up)"
[ -n "$m" ] || { m=$(sine_start); echo "sine_module=$m"; sleep 2; }
id=$(rdma_id); f0=$(faults); echo "rdma_id=$id faults_before=$f0 irqs_before: $(sysmmu_irqs)"
if [ -n "$id" ]; then
    for c in 0 1 2 3; do echo "unmap $c" > /sys/kernel/debug/abox/test; done
    printf 'M12R2_STORM_INJECTED uptime=%s id=%s (all RDMA channels)\n' "$(up)" "$id"
    for i in 1 2 3 4 5 6; do
        sleep 15
        printf 'T=%s faults=%s storms=%s lockups=%s state=%s failed=%s irqs: %s\n' "$(up)" "$(faults)" "$(storms)" \
            "$(lockups)" "$(systemctl show -p SystemState --value)" "$(systemctl show -p NFailedUnits --value)" \
            "$(sysmmu_irqs)"
    done
else
    echo "M12R2_STORM_SKIP no rdma id seen"
fi
printf '\nM12R2_STORM_LOG\n'
dmesg | grep -a -E 'TEST:|PAGE FAULT|fault storm|ABOX IOMMU fault|ABOX CPU halted|re-armed|lockup|panic' | tail -n 40 | mask
sine_stop "$m"

# ---------------------------------------------------------------- 3. re-arm after a power cycle
printf '\nM12R2_REARM_START uptime=%s\n' "$(up)"
sink_suspend 1; sleep 20
sink_suspend 0; sleep 5
m=$(sine_start); echo "sine_module=$m"; sleep 10
sine_stop "$m"
capture sh -c "dmesg | grep -a -E 'fault storm|re-armed' | tail -n 6"
printf 'T=%s faults=%s storms=%s lockups=%s irqs: %s\n' "$(up)" "$(faults)" "$(storms)" "$(lockups)" "$(sysmmu_irqs)"

printf '\nM12R2_AFTER uptime=%s\n' "$(up)"
capture systemctl show -p SystemState -p NFailedUnits
pa pactl set-sink-mute sink.primary-out 0
h2=$(sha256sum /dev/sda3 2>/dev/null | cut -d' ' -f1)
[ -n "$h1" ] && [ "$h1" = "$h2" ] && echo "M12R2_EFS_HASH equal across the session (value not printed)" || echo "M12R2_EFS_HASH differs or unreadable"
f=$(faults); s=$(storms); l=$(lockups)
if [ "$f" -gt 0 ] && [ "$s" -gt 0 ] && [ "$l" -eq 0 ]; then
    echo "M12R2_CONTAINED=yes faults=$f storms=$s lockup_lines=$l alive_at=$(up)"
else
    echo "M12R2_CONTAINED=no faults=$f storms=$s lockup_lines=$l alive_at=$(up)"
fi
rm -f /run/m12r2-expect
printf '\nM12R2_DONE uptime=%s\n' "$(up)"
