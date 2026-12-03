#!/bin/sh
# M12.6 A: repowerd unmasked + the touch controller powered down on panel blank (fb notifier).
#  * command line: repowerd mask gone, sleep.target and a50-enable-autosuspend still masked;
#  * repowerd loaded and running (UnitFileState=enabled, no restarts);
#  * the owner presses Power ~10 times: each blank should drop the touch IRQ count to a stop (CE off) and each unblank
#    bring the controller back; /sys/class/graphics/fb0/blank follows 0<->4 and the decon logs blank/unblank;
#  * touch works after unblank; multi-user, no faults, short soak; stock restored by the runner.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
mask() { sed -E 's/[0-9]{10,}/<digits>/g'; }
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP' || true; }
irq() { grep -E 'mip4_ts' /proc/interrupts | awk '{s=0; for (i=2; i<=9; i++) s+=$i; print s}' | head -n 1; }
tdev() { dmesg | grep -a -c 'M12.6: panel blank powers'; }
snap() {
    printf 'T=%s fb_blank=%s touch_irq=%s decon=%s umr=%s repowerd=%s/%s\n' "$(up)" \
        "$(cat /sys/class/graphics/fb0/blank 2>/dev/null)" "$(irq)" \
        "$(dmesg | grep -a -c -E 'a50-decon.*(blank|unblank)' 2>/dev/null || echo 0)" \
        "$(systemctl show repowerd.service -p NRestarts --value 2>/dev/null)" \
        "$(systemctl show repowerd.service -p ActiveState --value 2>/dev/null)" \
        "$(systemctl show repowerd.service -p UnitFileState --value 2>/dev/null)"
}
printf 'M126A_START uptime=%s\n' "$(up)"
wait_up 120
printf '\nM126A_CMDLINE\n'
tr ' ' '\n' < /proc/cmdline | grep -E '^systemd\.mask=' | sort
printf '\nM126A_REPOWERD\n'
printf 'cmd: systemctl show repowerd.service -p Id -p LoadState -p UnitFileState -p ActiveState -p SubState -p NRestarts\n'
systemctl show repowerd.service -p Id -p LoadState -p UnitFileState -p ActiveState -p SubState -p NRestarts 2>&1
printf '\nM126A_STATE\n'
snap
printf 'touch_devs=%s\n' "$(ls /dev/input/event* 2>/dev/null | wc -l)"
printf 'irq_before=%s\n' "$(irq)"
printf '\nM126A_CYCLES (owner: press Power ~10 times; touch the screen after the last unblank)\n'
prev=$(snap | sed -E 's/^T=[0-9]+ //')
while [ "$(up)" -lt 420 ]; do
    sleep 5
    cur=$(snap | sed -E 's/^T=[0-9]+ //')
    if [ "$cur" != "$prev" ]; then snap; prev="$cur"; fi
done
printf '\nM126A_END\n'
snap
printf 'irq_after=%s\n' "$(irq)"
printf 'fb_blank_end=%s\n' "$(cat /sys/class/graphics/fb0/blank 2>/dev/null)"
printf 'touch_notifier_msgs=%s\n' "$(tdev)"
printf '\nM126A_LOG\n'
dmesg | grep -a -E 'a50-decon.*(blank|unblank)|M12.6|mip4' | tail -n 25 | sed -E 's/[0-9]{10,}/<digits>/g'
printf 'faults=%s\n' "$(faults)"
printf '\nM126A_DONE uptime=%s\n' "$(up)"
