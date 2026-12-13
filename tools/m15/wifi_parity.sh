#!/bin/sh
# M15.2: Wi-Fi latency/throughput with power save on and off, plus the driver's power-save knobs.
# Run the identical script on stock and on 6.18 so the comparison is one-variable.
# Usage: wifi_parity.sh PHONE_IP OUT_FILE     (the ping is host->phone over the Wi-Fi path)
set -eu
ip=${1:?usage: wifi_parity.sh PHONE_IP OUT_FILE}
out=${2:?usage: wifi_parity.sh PHONE_IP OUT_FILE}
S() { timeout "${2:-40}" ssh -o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171 "root@$ip" "$1"; }
mask() { sed -E 's/([0-9]{1,3}\.){3}[0-9]{1,3}/<ip>/g; s/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/<mac>/g; s/[0-9]{10,}/<digits>/g'; }
latency() {
    printf '  ping 10x: '
    ping -c 10 -q -W 2 "$ip" 2>/dev/null | tail -1 | sed 's/^/ /' || echo "(no reply)"
}
throughput() {
    t0=$(date +%s%N)
    dd if=/dev/zero bs=1M count=20 2>/dev/null | ssh -o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171 "root@$ip" 'cat > /dev/null' || true
    t1=$(date +%s%N)
    awk -v d=$(( (t1 - t0) / 1000000 )) 'BEGIN {printf "  host->phone 20 MiB: %.1f s  %.1f Mbit/s\n", d/1000, 20*8*1000/d}'
}
{
echo "kernel=$(S 'uname -r')"
echo "power_save knob: $(S 'iw dev wlan0 get power_save' 2>/dev/null || echo none)"
S 'for p in /sys/module/scsc_wlan/parameters/*; do printf "  param %s=%s\n" "$(basename $p)" "$(cat $p 2>/dev/null)"; done 2>/dev/null | head -12'
echo "link: $(S 'iw dev wlan0 link | grep -E "signal|bitrate|freq" | tr "\n" " "')"
echo "== power save ON (as booted) =="
latency; throughput
echo "== power save OFF =="
S 'iw dev wlan0 set power_save off' || echo "  (cannot toggle)"
sleep 2
echo "  state: $(S 'iw dev wlan0 get power_save' 2>/dev/null)"
latency; throughput
echo "== restore power save ON =="
S 'iw dev wlan0 set power_save on' || true
echo "  state: $(S 'iw dev wlan0 get power_save' 2>/dev/null)"
} > "$out" 2>&1
mask < "$out" > "$out.m" && mv "$out.m" "$out"
cat "$out"
