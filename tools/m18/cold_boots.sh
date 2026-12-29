#!/bin/bash
# M18.1 / S1: series of cold boots over the USB cable. Run on the laptop, owner next to the phone.
#   tools/m18/cold_boots.sh [COUNT] [OUTFILE]
# Each round: normal power-off, wait until the phone is gone, ask the owner to press the power button, wait for the
# system, check it. "Up" means systemd reports running (or names the failed units) and the Lomiri process exists.
# Nothing is flashed or changed. A round that does not come back within 180 s counts as failed and ends the series.
set -u
N=${1:-10}; OUT=${2:-/dev/stdout}
SSHO=(-o BatchMode=yes -o ConnectTimeout=3 -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171)
P=${PHONE:-root@10.15.19.82}
r() { timeout "${T:-20}" ssh "${SSHO[@]}" "$P" "$@" 2>/dev/null; }
up() { r true; }
up || { echo "phone not reachable on $P"; exit 1; }
last=$(r 'cat /proc/sys/kernel/random/boot_id'); ok=0
image=$(r 'md5sum < /proc/version | cut -c1-12')  # every round must run the image of the start
[ -n "$last" ] && [ -n "$image" ] || { echo "boot id or image not readable"; exit 1; }
echo "image $image $(r 'uname -r')" | tee -a "$OUT"
for i in $(seq 1 "$N"); do
	r 'sync; systemctl poweroff' >/dev/null
	t=$(date +%s); while up; do [ $(( $(date +%s) - t )) -lt 90 ] || { echo "round $i: FAIL no power-off" | tee -a "$OUT"; exit 1; }; sleep 2; done
	sleep 12
	printf '\a>>> round %s of %s: hold the power button until the logo shows, then press Enter here: ' "$i" "$N" >&2; read -r _
	t=$(date +%s); until up; do [ $(( $(date +%s) - t )) -lt 180 ] || { echo "round $i: FAIL not up after 180 s" | tee -a "$OUT"; exit 1; }; sleep 1; done
	# T: the loop below may take 90 s. Every field must be there and a number; a lost connection or an empty field is a failure.
	res=$(T=120 r 'for n in $(seq 45); do s=$(systemctl is-system-running); case $s in running|degraded) break;; esac; sleep 2; done
		id=$(cat /proc/sys/kernel/random/boot_id); f=$(dmesg | grep -a -c -E "Unable to handle|SError|Internal error|kernel BUG|Oops|blocked for more")
		echo "$id $(md5sum < /proc/version | cut -c1-12) $(uname -r) $s up=$(cut -d. -f1 /proc/uptime)s lomiri=$(pgrep -c -x lomiri) faults=$f failed=[$(systemctl --failed --plain --no-legend | cut -d" " -f1 | tr "\n" " ")]"') || res="no complete answer: $res"
	id=${res%% *}
	v=FAIL; [ "$id" != "$last" ] && [[ $res =~ ^[0-9a-f-]{36}\ $image\ 6\.18[^\ ]*\ running\ up=[0-9]+s\ lomiri=[1-9][0-9]*\ faults=0\ failed=\[ ]] && v=PASS
	res=${res#* }
	last=$id; [ $v = PASS ] && ok=$((ok + 1))
	echo "round $i: $v ssh after $(( $(date +%s) - t )) s, $res" | tee -a "$OUT"
done
echo "cold boots: $ok of $N passed" | tee -a "$OUT"; [ "$ok" = "$N" ]
