#!/bin/sh
# M12.6 C: does the touch controller really power down while the panel is blanked? Samples every 2 s: the mip4_ts IRQ
# count (frozen = IRQ disabled / CE off), its delta, fb0/blank, the decon blank/unblank count and repowerd state.
# Owner: press Power once, leave the screen black ~30 s, press again to wake; repeat ~3 times; then touch the screen.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
up() { cut -d. -f1 /proc/uptime; }
wait_up() { while [ "$(up)" -lt "$1" ]; do sleep 1; done; }
faults() { dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Kernel panic|soft lockup|hard LOCKUP' || true; }
irq() { grep -E 'mip4_ts' /proc/interrupts | awk '{s=0; for (i=2; i<=9; i++) s+=$i; print s}' | head -n 1; }
printf 'M126C_START uptime=%s\n' "$(up)"
wait_up 100
printf 'masks: '; tr ' ' '\n' < /proc/cmdline | grep -E '^systemd\.mask=' | sort | tr '\n' ' '; echo
printf 'repowerd: %s\n' "$(systemctl show repowerd.service -p ActiveState --value)/$(systemctl show repowerd.service -p UnitFileState --value)/restarts=$(systemctl show repowerd.service -p NRestarts --value)"
printf '\nM126C_SAMPLES (owner: Power -> blank ~30 s -> Power -> wake, ~3 times, then touch)\n'
p=0
while [ "$(up)" -lt 400 ]; do
    i=$(irq); [ -z "$i" ] && i=0
    d=$((i - p)); p=$i
    printf 'T=%s irq=%s delta=%s fb=%s decon=%s repowerd=%s\n' "$(up)" "$i" "$d" \
        "$(cat /sys/class/graphics/fb0/blank 2>/dev/null)" \
        "$(dmesg | grep -a -c -E 'a50-decon.*(blank|unblank)' 2>/dev/null || echo 0)" \
        "$(systemctl show repowerd.service -p NRestarts --value 2>/dev/null)"
    sleep 2
done
printf '\nM126C_END\n'
printf 'irq_end=%s fb_end=%s\n' "$(irq)" "$(cat /sys/class/graphics/fb0/blank 2>/dev/null)"
dmesg | grep -a -E 'a50-decon.*(blank|unblank)|M12.6' | tail -n 12 | sed -E 's/[0-9]{10,}/<digits>/g'
printf 'faults=%s\n' "$(faults)"
printf '\nM126C_DONE uptime=%s\n' "$(up)"
