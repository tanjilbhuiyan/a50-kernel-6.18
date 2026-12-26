#!/bin/bash
# Host side: time USB changes until the phone answers with a new boot id. Read-only. usage: watch_restart.sh OLD_BOOT_ID8 MAX_S
S() { timeout 5 ssh -n -o BatchMode=yes -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171 -o ConnectTimeout=3 root@10.15.19.82 "$@" 2>/dev/null; }
T0=$(date +%s); last=x
while [ $(( $(date +%s)-T0 )) -lt "$2" ]; do
	now=$(lsusb | grep -oE '1209:[0-9a-f]{4}|04e8:[0-9a-f]{4}|04b9:[0-9a-f]{4}' | tr '\n' ' ')
	[ "$now" != "$last" ] && { echo "$(date +%T) usb: ${now:-gone}"; last=$now; c=1; }
	if [ -n "$now" ] && [ -n "$c" ]; then
		r=$(S 'echo "$(cut -c1-8 /proc/sys/kernel/random/boot_id) uptime=$(cut -d. -f1 /proc/uptime) $(uname -r) cards=$(grep -c "^ *[0-9]" /proc/asound/cards)"')
		[ -n "$r" ] && [ "${r%% *}" != "$1" ] && { echo "$(date +%T) new boot $r"; exit 0; }
		[ "${r%% *}" = "$1" ] && c=
	fi
	sleep 0.5
done
echo "$(date +%T) no new boot within $2 s"; exit 1
