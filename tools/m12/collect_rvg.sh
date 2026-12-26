#!/bin/sh
# rvg: USB, PMIC rails and sound card on 6.18, sampled to uptime 300 s. Read-only.
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
up() { cut -d. -f1 /proc/uptime; }
echo "M16RVG_START uptime=$(up)"
dmesg | grep -a -E 'A50USB|LDO|regulator_3v3|s2mpu09|rt5665'
while :; do
    echo "SAMPLE uptime=$(up) udc=$(cat /sys/class/udc/*/state) cards=$(grep -c '^ *[0-9]' /proc/asound/cards) faults=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|soft lockup|Oops')"
    [ "$(up)" -ge 300 ] && break
    sleep 30
done
for r in /sys/class/regulator/*; do
    n=$(cat "$r/name")
    case $n in regulator_3v3|VDD_BTP_3P3|vdd_ldo37|vdd_ldo14) echo "RAIL $n uV=$(cat "$r/microvolts") $(cat "$r/state") users=$(cat "$r/num_users")";; esac
done
echo "CARDS"; cat /proc/asound/cards
echo "PCM"; cat /proc/asound/pcm
echo "DEFERRED"; cat /sys/kernel/debug/devices_deferred
echo "PULSE $(su phablet -c 'XDG_RUNTIME_DIR=/run/user/32011 timeout 5 pactl list short sinks' 2>&1 | tr '\n\t' ';,')"
echo "MMC $(ls /sys/class/mmc_host/*/ 2>/dev/null | grep -c 'mmc[0-9]:')"
echo "M16RVG_DONE uptime=$(up)"
