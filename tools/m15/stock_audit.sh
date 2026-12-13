#!/bin/sh
# M15.1: read-only stock (4.14) parity audit. No writes to the phone, no flashing.
# Measures the "?" rows of docs/11-parity.md with the method that will be reused on 6.18.
# Usage: stock_audit.sh STOCK_IP OUT_FILE
set -eu
ip=${1:?usage: stock_audit.sh STOCK_IP OUT_FILE}
out=${2:?usage: stock_audit.sh STOCK_IP OUT_FILE}
sshp() { timeout "${2:-60}" ssh -o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171 "root@$ip" "$1"; }
mask() { sed -E 's/([0-9]{1,3}\.){3}[0-9]{1,3}/<ip>/g; s/([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}/<mac>/g; s/[0-9]{10,}/<digits>/g'; }
{
echo "== identity (read-only) =="
sshp 'printf "kernel=%s\n" "$(uname -r)"; getprop ro.product.device; getprop ro.build.version.release' | mask
echo
echo "== G14 microSD (dwmmc2) =="
sshp 'ls /sys/class/mmc_host/ 2>/dev/null | tr "\n" " "; echo; for h in /sys/class/mmc_host/*; do printf "%s type=%s name=%s\n" "$h" "$(cat $h/../mmc_host/*/type 2>/dev/null | head -1)" "$(basename $(readlink -f $h))"; done 2>/dev/null | head -8; echo "blocks:"; ls /dev/block/mmcblk* 2>/dev/null | head -5; echo "dwmmc devices:"; ls /sys/bus/platform/devices/ | grep -i dwmmc' | mask
echo
echo "== G15 headset jack (RT5665 JD1/JD2, switch class) =="
sshp 'ls /sys/class/switch/ 2>/dev/null | tr "\n" " "; echo; cat /sys/class/switch/h2w/state 2>/dev/null; for f in /sys/class/sec/switch/*; do printf "%s=%s\n" "$f" "$(cat $f 2>/dev/null)"; done 2>/dev/null | head -12; echo "input switches:"; grep -a -B2 -A6 "EV_SW\|Switch" /proc/bus/input/devices 2>/dev/null | head -20' | mask
echo
echo "== G16 flashlight (sm5713-fled / leds class) =="
sshp 'ls -d /sys/class/leds/* /sys/class/leds 2>/dev/null | head -10; echo "leds-sec:"; ls /sys/class/leds/leds-sec/ 2>/dev/null | head -8; echo "torch:"; cat /sys/class/leds/leds-sec/torch 2>/dev/null; echo "fled devices:"; for f in /sys/bus/i2c/devices/*/name; do n=$(cat $f 2>/dev/null); case "$n" in *fled*|*flash*) echo "  $n $(dirname $f)";; esac; done | head -5' | mask
echo
echo "== G17 NFC (sec-nfc) =="
sshp 'ls /dev/nfc* /dev/pn544* 2>/dev/null | tr "\n" " "; echo; ls /sys/class/nfc/ 2>/dev/null; grep -l nfc /sys/bus/i2c/devices/*/name 2>/dev/null | while read -r f; do echo "  $(cat $f)"; done | head -3; getprop | grep -i -E "nfc" | head -3' | mask
echo
echo "== P4 hall (SW_LID / gpio-keys) =="
sshp 'grep -a -A8 "gpio-keys" /proc/bus/input/devices 2>/dev/null | head -14; cat /sys/class/input/*/name 2>/dev/null | grep -i -E "hall|cover|gpio" | head -5' | mask
echo
echo "== P5 VoLTE / HFP capability flags =="
sshp 'getprop | grep -i -E "volte|vt\.|ims" | head -6; dumpsys telephony.registry 2>/dev/null | grep -i -E "volte|ims" | head -4' | mask
echo
echo "== Wi-Fi link (P3) =="
sshp 'ct=$(cat /sys/class/net/wlan0/operstate 2>/dev/null); echo "operstate=$ct"; iw dev wlan0 info 2>/dev/null | grep -E "ssid|freq|channel|txpower"; iw dev wlan0 link 2>/dev/null | grep -E "signal|bitrate|freq" | head -4'
echo
echo "== Wi-Fi latency + throughput (host->phone, /dev/null sink) =="
gw=$(sshp 'ip route 2>/dev/null | awk "/^default/ {print \$3; exit}"' 30 | head -1)
echo "gateway=$gw"
printf 'ping (10x): '
sshp "ping -c 10 -q -W 2 $gw 2>/dev/null | tail -2 | head -1" 40
gw_hz() { date +%s%N; }
printf 'host->phone 50 MiB: '
t0=$(date +%s%N)
dd if=/dev/zero bs=1M count=50 2>/dev/null | ssh -o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171 "root@$ip" 'cat > /dev/null' || true
t1=$(date +%s%N)
awk -v d=$(( (t1 - t0) / 1000000 )) 'BEGIN {printf "%.1f ms  %.1f Mbit/s\n", d, 50*8/d*1000/1000}'
printf 'phone->host 50 MiB: '
t0=$(date +%s%N)
bytes=$(ssh -o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=yes -o HostKeyAlias=192.168.0.171 "root@$ip" 'dd if=/dev/zero bs=1M count=50 2>/dev/null' | wc -c || echo 0)
t1=$(date +%s%N)
awk -v d=$(( (t1 - t0) / 1000000 )) -v b="$bytes" 'BEGIN {printf "%d bytes  %.1f ms  %.1f Mbit/s\n", b, d, b*8/d/1000}' 
echo
echo "== audio/telephony consumers present on stock (for M15.4/M15.2) =="
sshp 'ls /vendor/lib/hw/ 2>/dev/null | grep -i -E "audio|nfc" | head -6; ls /system/lib64/hw/ 2>/dev/null | grep -i -E "audio|nfc" | head -6' | mask
} > "$out" 2>&1
mask < "$out" > "$out.masked" && mv "$out.masked" "$out"
wc -l "$out"
