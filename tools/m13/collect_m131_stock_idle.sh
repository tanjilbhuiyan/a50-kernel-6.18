#!/bin/sh
# M13.1: read-only stock 4.14 idle/suspend baseline. Holds one wakelock (m13_stock) for the window so the phone
# cannot autosuspend mid-measurement (the 6.18 tests run without suspend), and releases it at the end.
# No other state change. Prints per-CPU cpuidle counters before/after a 150 s window, clockevents, MCT/timer IRQs,
# cpupm power modes, suspend_stats, top wakeup sources, battery current.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C
case "$(uname -r)" in 4.14.194*) ;; *) echo "not stock"; exit 1;; esac
echo m13_stock > /sys/power/wake_lock 2>/dev/null && echo "wakelock=held" || echo "wakelock=unavailable"
trap 'echo m13_stock > /sys/power/wake_unlock 2>/dev/null' EXIT
up() { cut -d. -f1 /proc/uptime; }
st() { for c in 0 1 2 3 4 5 6 7; do d=/sys/devices/system/cpu/cpu$c/cpuidle; for s in $d/state*; do [ -d "$s" ] || continue
  printf 'cpu%s %s name=%s usage=%s time=%s' "$c" "${s##*/}" "$(cat $s/name)" "$(cat $s/usage)" "$(cat $s/time)"
  for f in rejected above below disable; do [ -f "$s/$f" ] && printf ' %s=%s' "$f" "$(cat $s/$f)"; done; echo; done; done; }
echo "M131_START uptime=$(up) kernel=$(uname -r)"
echo "M131_DISPLAY $(cat /sys/class/backlight/*/brightness 2>/dev/null | head -1) bl_power=$(cat /sys/class/backlight/*/bl_power 2>/dev/null | head -1)"
echo "M131_DRIVER current=$(cat /sys/devices/system/cpu/cpuidle/current_driver 2>/dev/null) gov=$(cat /sys/devices/system/cpu/cpuidle/current_governor_ro 2>/dev/null)$(cat /sys/devices/system/cpu/cpuidle/current_governor 2>/dev/null)"
for c in 0 4; do for s in /sys/devices/system/cpu/cpu$c/cpuidle/state*; do echo "M131_STATEDEF cpu$c ${s##*/} name=$(cat $s/name) desc=$(cat $s/desc) latency=$(cat $s/latency) residency=$(cat $s/residency)"; done; done
echo "M131_CLOCKEVENT $(for d in /sys/devices/system/clockevents/clockevent*; do printf '%s=%s ' "${d##*/}" "$(cat $d/current_device 2>/dev/null)"; done)"
echo "M131_BROADCAST $(cat /sys/devices/system/clockevents/broadcast/current_device 2>/dev/null)"
echo "M131_CLOCKSOURCE $(cat /sys/devices/system/clocksource/clocksource0/current_clocksource 2>/dev/null)"
echo "M131_CPUPM $(ls /sys/power/cpupm 2>/dev/null | tr '\n' ' ')"
for f in /sys/power/cpupm/*; do [ -f "$f" ] && echo "    ${f##*/}: $(cat $f 2>/dev/null | tr '\n' ' ' | cut -c1-200)"; done
echo "M131_SUSPEND_STATS"; for f in success fail failed_suspend last_failed_dev last_failed_errno; do echo "    $f=$(cat /sys/power/suspend_stats/$f 2>/dev/null | tr '\n' ' ')"; done
echo "M131_BEFORE uptime=$(up) current_now=$(cat /sys/class/power_supply/battery/current_now 2>/dev/null)"; st
grep -a -i -E 'mct|arch_timer|IPI|Rescheduling|Function call|Timer broadcast' /proc/interrupts | sed 's/^/    IRQ_BEFORE /'
sleep 150
echo "M131_AFTER uptime=$(up) current_now=$(cat /sys/class/power_supply/battery/current_now 2>/dev/null)"; st
grep -a -i -E 'mct|arch_timer|IPI|Rescheduling|Function call|Timer broadcast' /proc/interrupts | sed 's/^/    IRQ_AFTER /'
echo "M131_WAKEUP_TOP"; awk 'NR>1 {print $6, $1}' /sys/kernel/debug/wakeup_sources 2>/dev/null | sort -rn | head -12 | sed 's/^/    /'
echo "M131_DONE uptime=$(up)"
