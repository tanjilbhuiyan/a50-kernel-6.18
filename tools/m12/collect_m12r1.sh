#!/bin/sh
# M12.1 R1: containment boot for ADR-0013 (A + D) on the m12r1 images (S9 + throttled/deferred reports +
# no unmap on a timed-out RDMA stop + TEST-ONLY debugfs hook; console=tty0 removed, console=ram only).
#
# Silent by construction: the sink is muted (volume 0) before any stream starts, so the DSP still runs the RDMA but
# nothing is audible. Order matters — the ADR-0013 A path is exercised first on a healthy DSP, the deliberate fault
# storm last, because the storm can leave the DSP faulting.
#
#   1. A-path: force a stop timeout (hook), close the stream -> the mapping must be kept (no unmap, no storm);
#      reopen -> the stale mapping must be cleared and the stream must work.
#   2. Storm: unmap a live RDMA ring (hook) -> faults appear, rate-limited/deferred, no lockup, no panic, shell alive.
# Started detached by run_m12r1.sh; output /run/m12r1-live.txt.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
mask() { sed -E 's/[0-9]{10,}/<digits>/g'; }
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1 | mask; printf 'RC=%s\n' "$?"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c 'PAGE FAULT' || true; }
lockups() { dmesg | grep -a -c -E 'soft lockup|hard LOCKUP|Kernel panic' || true; }
UENV="XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus"
pa() { timeout 15 runuser -u phablet -- env $UENV "$@" 2>&1; }
sine_start() { pa pactl load-module module-sine sink=sink.primary-out frequency=440; }
sine_stop() { [ -n "$1" ] && pa pactl unload-module "$1"; }
rdma_id() { dmesg | grep -a -o 'abox_rdma_trigger\[[0-9]*\](1)' | tail -n 1 | sed -E 's/.*\[([0-9]+)\]\(1\)/\1/'; }
h1=$(sha256sum /dev/sda3 2>/dev/null | cut -d' ' -f1)

printf 'M12R1_START uptime=%s\n' "$(up)"
wait_up 200
capture cat /proc/uptime
printf '\nM12R1_CONSOLES\n'
capture cat /proc/consoles
printf '\nM12R1_CMDLINE\n'
tr ' ' '\n' < /proc/cmdline | grep -E '^(console|systemd\.mask|loglevel|ignore_loglevel)' | sort
printf '\nM12R1_PRE\n'
capture systemctl show -p SystemState -p NFailedUnits
capture sh -c 'ls -l /sys/kernel/debug/abox/test 2>&1'
capture sh -c "dmesg | grep -a -c 'PAGE FAULT'; dmesg | grep -a -c -E 'soft lockup|Kernel panic'"
v=$(amixer -c 0 cget "name=TFA Calibration" 2>/dev/null | sed -n 's/^ *: values=//p')
[ -n "$v" ] && [ -s /run/m12r1-expect ] && [ "$v" = "$(cat /run/m12r1-expect)" ] && echo "M12R1_CALIBRATION matches the stock record (value not printed)" || echo "M12R1_CALIBRATION DIFFERS or unreadable"

# Silence the sink; the DSP still runs the stream (mute is applied in the HAL/DSP path).
printf '\nM12R1_MUTE\n'
pa pactl set-sink-mute sink.primary-out 1
pa pactl set-sink-volume sink.primary-out 0
pa pactl list short sinks | head -n 3

# ---------------------------------------------------------------- A-path (ADR-0013 A)
printf '\nM12R1_A_START uptime=%s\n' "$(up)"
m=$(sine_start); echo "sine_module=$m"; sleep 2
id=$(rdma_id); echo "rdma_id=$id"
sine_stop "$m"; sleep 1

if [ -n "$id" ]; then
    printf 'M12R1_A_FORCE uptime=%s id=%s (forcing on all RDMA channels)\n' "$(up)" "$id"
    for c in 0 1 2 3; do echo "stoptimeout $c" > /sys/kernel/debug/abox/test; done
    m=$(sine_start); echo "sine_module=$m"; sleep 3
    printf 'M12R1_A_CLOSE uptime=%s (the stop must time out and keep the mapping)\n' "$(up)"
    sine_stop "$m"; sleep 3
    capture sh -c "dmesg | grep -a -E 'RDMA did not stop|keeping the IOMMU mapping|RDMA disable timeout' | tail -n 6"
    capture sh -c "dmesg | grep -a -c 'PAGE FAULT'"
    printf 'M12R1_A_REOPEN uptime=%s\n' "$(up)"
    m=$(sine_start); echo "sine_module=$m"; sleep 3
    capture sh -c "dmesg | grep -a -E 'cleared the mapping kept after a stop timeout|still running after a stop timeout' | tail -n 3"
    capture sh -c "dmesg | grep -a -c 'PAGE FAULT'"
    sine_stop "$m"; sleep 2
else
    echo "M12R1_A_SKIP no rdma id seen"
fi

# ---------------------------------------------------------------- storm (report containment + D)
printf '\nM12R1_STORM_START uptime=%s\n' "$(up)"
f0=$(faults)
m=$(sine_start); echo "sine_module=$m"; sleep 2
id=$(rdma_id); echo "rdma_id=$id faults_before=$f0"
if [ -n "$id" ]; then
    for c in 0 1 2 3; do echo "unmap $c" > /sys/kernel/debug/abox/test; done
    printf 'M12R1_STORM_INJECTED uptime=%s id=%s (all RDMA channels)\n' "$(up)" "$id"
    for i in 1 2 3 4 5 6; do
        sleep 15
        printf 'T=%s faults=%s lockup_lines=%s state=%s failed=%s\n' "$(up)" "$(faults)" "$(lockups)" \
            "$(systemctl show -p SystemState --value)" "$(systemctl show -p NFailedUnits --value)"
    done
else
    echo "M12R1_STORM_SKIP no rdma id seen"
fi
printf '\nM12R1_STORM_LOG\n'
dmesg | grep -a -E 'PAGE FAULT|ABOX IOMMU fault|ABOX CPU halted|RDMA|lockup|panic' | tail -n 40 | mask
printf '\nM12R1_AFTER uptime=%s\n' "$(up)"
capture systemctl show -p SystemState -p NFailedUnits
pa pactl set-sink-mute sink.primary-out 0
h2=$(sha256sum /dev/sda3 2>/dev/null | cut -d' ' -f1)
[ -n "$h1" ] && [ "$h1" = "$h2" ] && echo "M12R1_EFS_HASH equal across the session (value not printed)" || echo "M12R1_EFS_HASH differs or unreadable"
f=$(faults); l=$(lockups)
if [ "$f" -gt 0 ] && [ "$l" -eq 0 ]; then
    echo "M12R1_CONTAINED=yes faults=$f lockup_lines=$l alive_at=$(up)"
else
    echo "M12R1_CONTAINED=no faults=$f lockup_lines=$l alive_at=$(up)"
fi
rm -f /run/m12r1-expect
printf '\nM12R1_DONE uptime=%s\n' "$(up)"
