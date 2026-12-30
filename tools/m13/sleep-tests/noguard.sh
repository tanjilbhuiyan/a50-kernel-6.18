SP=/tmp/claude-1001/s/794689561103/scratchpad
b=$(timeout 6 bash $SP/p.sh -n 'cat /proc/sys/kernel/random/boot_id; sync; setsid sh -c "sleep 1; systemctl reboot" >/dev/null 2>&1 < /dev/null &' | head -1)
for i in $(seq 40); do sleep 2; n=$(timeout 5 bash $SP/p.sh -n 'cat /proc/sys/kernel/random/boot_id' 2>/dev/null); [ -n "$n" ] && [ "$n" != "$b" ] && break; done
export PRE="rm -f /run/a50-apmwdt; ls /run/a50-apmwdt 2>&1 | tail -1; systemctl is-enabled sleep.target"
bash $SP/plain.sh noguard wifi
