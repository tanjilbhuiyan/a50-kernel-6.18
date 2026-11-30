#!/bin/sh
# M11.4 X1: deliberate ABOX SysMMU fault injection on the S9 images (rate-limited + deferred fault report).
# The R13 storm is intermittent (2 of 8 boots), so this boot provokes the same class of event on purpose: a
# PulseAudio sine stream makes the DSP run, then the ABOX platform devices are unbound. Their remove paths unmap the
# firmware/stream IOVAs while the DSP keeps running, which is exactly the "DMA master reads an unmapped IOVA" case the
# fault report handles. The test passes if faults appear and the machine keeps running with the report in the log
# (no CPU stall, no panic); it fails if the boot panics or the shell stops making progress.
# Started detached by run_m114x1.sh; output /run/m114x1-live.txt.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
mask() { sed -E 's/[0-9]{10,}/<digits>/g'; }
capture() { printf '\nCMD:'; printf ' %s' "$@"; printf '\n'; timeout 60 "$@" 2>&1 | mask; printf 'RC=%s\n' "$?"; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c 'PAGE FAULT' || true; }
lockups() { dmesg | grep -a -c -E 'soft lockup|Kernel panic|hard LOCKUP' || true; }
UENV="XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus"

printf 'X1_START uptime=%s\n' "$(up)"
wait_up 200
capture cat /proc/uptime
printf '\nX1_PRE\n'
capture systemctl show -p SystemState -p NFailedUnits
printf 'mask_words='
tr ' ' '\n' < /proc/cmdline | grep -E '^systemd\.mask=' | sort | tr '\n' ' '; echo
printf 'faults_before=%s\n' "$(faults)"

# Put the DSP in a running state: a 440 Hz sine through PulseAudio/the Android audio HAL.
printf '\nX1_STREAM\n'
m=$(timeout 25 runuser -u phablet -- env $UENV pactl load-module module-sine sink=sink.primary-out frequency=440 2>&1)
printf 'sine_module=%s\n' "$m"
sleep 3
capture sh -c "dmesg | grep -a -E 'abox_rdma_trigger|abox_iommu_map|RDMA' | tail -n 6"

# Inject: unbind the ABOX platform devices; their remove paths unmap IOVAs the DSP may still read.
printf '\nX1_INJECT uptime=%s\n' "$(up)"
for d in /sys/bus/platform/drivers/samsung-abox /sys/bus/platform/drivers/samsung-abox-vss \
         /sys/bus/platform/drivers/samsung-abox-if /sys/bus/platform/drivers/samsung-abox-rdma \
         /sys/bus/platform/drivers/samsung-abox-gic; do
    [ -d "$d" ] || { printf 'driver_dir_missing=%s\n' "$d"; continue; }
    for e in "$d"/*; do
        [ -e "$e" ] || continue
        n=${e##*/}
        printf 'unbind %s: ' "$n"
        if echo "$n" > "$d/unbind" 2>/dev/null; then echo ok; else echo failed; fi
        sleep 1
    done
done

# Observation: the script continuing to run is the primary signal (the stall we are testing freezes this CPU/softirq).
printf '\nX1_OBSERVE\n'
for i in 1 2 3 4 5 6 7 8; do
    sleep 10
    printf 'T=%s faults=%s lockup_lines=%s state=%s failed=%s\n' "$(up)" "$(faults)" "$(lockups)" \
        "$(systemctl show -p SystemState --value)" "$(systemctl show -p NFailedUnits --value)"
done
printf '\nX1_LOG\n'
dmesg | grep -a -i -E 'abox|sysmmu|PAGE FAULT|lockup|panic|Unable to handle' | tail -n 60 | mask
printf '\nX1_AFTER uptime=%s\n' "$(up)"
capture systemctl show -p SystemState -p NFailedUnits
capture sh -c 'ls /sys/bus/platform/drivers/samsung-abox/ 2>&1 | head -n 3'
if [ "${m##* }" -gt 0 ] 2>/dev/null; then
    timeout 10 runuser -u phablet -- env $UENV pactl unload-module "${m##* }" >/dev/null 2>&1
fi

printf '\nX1_VERDICT\n'
f=$(faults); l=$(lockups)
if [ "$f" -gt 0 ] && [ "$l" -eq 0 ]; then
    echo "X1_CONTAINED=yes faults=$f lockup_lines=$l (machine still running at uptime $(up))"
elif [ "$f" -gt 0 ]; then
    echo "X1_CONTAINED=no faults=$f lockup_lines=$l"
else
    echo "X1_CONTAINED=unproven faults=0 lockup_lines=$l (no faults were produced by the injection)"
fi
rm -f /run/m114x1-expect
printf '\nX1_DONE uptime=%s\n' "$(up)"
