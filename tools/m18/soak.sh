#!/bin/sh
# M18.2: daily-use log on the phone, as root. The same script runs on stock 4.14 and on 6.18.
#   soak.sh start          log one line every 5 minutes to /home/phablet/soak-KERNEL.csv (ends at a restart)
#   soak.sh stop
#   soak.sh report FILE    drain per hour without charger, temperatures, memory, sleep share
# Only counters are logged: no names, numbers, addresses or positions.
B=/sys/class/power_supply/battery; I=${INTERVAL:-300}
v() { cat "$1" 2>/dev/null | head -1; }
line() {
	set -- $(v /proc/uptime)
	m=$(awk '/^MemAvailable/{a=$2} /^SwapFree/{f=$2} /^SwapTotal/{t=$2} END{print a "," t-f}' /proc/meminfo)
	s=$(awk '/^success/{a=$2} /^fail:/{b=$2} END{print a+0 "," b+0}' /sys/kernel/debug/suspend_stats 2>/dev/null)
	b=$(cat /sys/class/backlight/*/brightness 2>/dev/null | head -1)
	f=$(dmesg | grep -a -c -E 'Unable to handle|SError|Internal error|kernel BUG|Oops|blocked for more|Out of memory')
	echo "$(date +%s),${1%.*},$(v $B/capacity),$(v $B/status),$(v $B/current_now),$(v $B/voltage_now),$(v $B/temp),${b:-0},$m,${s:-0,0},$f"
}
case "$1" in
start) L=/home/phablet/soak-$(uname -r | cut -d. -f1,2).csv
	[ -s "$L" ] || echo "time,uptime,capacity,status,current,voltage,temp,brightness,mem_available_kb,swap_used_kb,suspend_ok,suspend_fail,faults" > "$L"
	systemd-run --unit=a50-soak --collect sh "$(readlink -f "$0")" loop "$L" && echo "logging to $L";;
loop) while :; do line >> "$2"; sleep "$I"; done;;
stop) systemctl stop a50-soak;;
report) awk -F, 'NR==1{next}
	{ if (p != "" && $4 != "Charging" && $4 != "Full" && ps == $4 && $1 > pt && $3 <= pc) { dt = $1 - pt; dc = pc - $3
	    if (pb > 0) { on += dt; onc += dc } else { off += dt; offc += dc } }
	  p = 1; pt = $1; pc = $3; ps = $4; pb = $8; n++; if ($7 > hot) hot = $7; if (low == "" || $9 < low) low = $9; if ($10 > sw) sw = $10
	  if (f0 == "") { f0 = $13; ok0 = $11; no0 = $12; t0 = $1; u0 = $2 } else if ($2 < pu) boots++
	  pu = $2; f = $13; ok = $11; no = $12; t = $1 }
	END { if (!n) { print "no data"; exit 1 }
	  printf "%d samples over %.1f h, restarts %d\n", n, (t - t0) / 3600, boots
	  if (on) printf "screen on, no charger: %.1f h, %.2f %% per hour\n", on / 3600, onc * 3600 / on
	  if (off) printf "screen off, no charger: %.1f h, %.2f %% per hour\n", off / 3600, offc * 3600 / off
	  printf "hottest battery %.1f C, lowest free memory %d MB, most swap %d MB\n", hot / 10, low / 1024, sw / 1024
	  printf "suspends ok %d, failed %d, kernel faults %d (since the last restart)\n", ok, no, f }' "$2";;
*) echo "usage: $0 start | stop | report FILE"; exit 2;;
esac
