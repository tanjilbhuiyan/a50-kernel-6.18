#!/bin/sh
# M18.2: automatic part of the parity checklist (docs/11-parity.md), on the phone as root, about 30 s, read-only.
# PASS/FAIL come from the running kernel. OWNER lines need hands, ears or eyes and are only listed.
# Prints no names, numbers or addresses.
p=0; f=0
c() { n=$1; shift; if "$@" >/dev/null 2>&1; then echo "PASS  $n"; p=$((p + 1)); else echo "FAIL  $n"; f=$((f + 1)); fi; }
s() { c "$1" sh -c "$2"; }
s "S1  kernel 6.18"                   'uname -r | grep -q "^6\.18"'
s "S1  system running"                'systemctl is-system-running | grep -q running'
s "S2  Lomiri process"                'pgrep -x lomiri'
s "S2  Mali device"                   '[ -c /dev/mali0 ]'
s "S3  touch and keys"                'grep -qi "mms\|mip4\|melfas" /proc/bus/input/devices && grep -qi "gpio.keys\|gpio_keys" /proc/bus/input/devices'
s "S3  vibrator"                      'ls /sys/class/timed_output/vibrator /sys/class/leds/vibrator 2>/dev/null | grep -q . || grep -qi vibra /proc/bus/input/devices'
s "S4  Wi-Fi connected"               'nmcli -t -f DEVICE,STATE dev | grep -q "^wlan0:connected"'
s "S4  WPA3 offered by the driver"    'iw phy 2>/dev/null | grep -qi "SAE"'
s "S5  USB configured"                 'grep -q configured /sys/class/udc/*/state'
s "S6  sound card"                    'grep -q "^ *0 " /proc/asound/cards'
s "S7  modem registered"              'dbus-send --system --print-reply --dest=org.ofono /ril_1 org.ofono.NetworkRegistration.GetProperties | grep -q "\"registered\"\|\"roaming\"" || dbus-send --system --print-reply --dest=org.ofono /ril_0 org.ofono.NetworkRegistration.GetProperties | grep -q "\"registered\"\|\"roaming\""'
s "S8  Bluetooth controller"          'ls /sys/class/bluetooth | grep -q hci0'
s "S9  battery and charger"           '[ "$(cat /sys/class/power_supply/battery/capacity)" -gt 0 ] && cat /sys/class/power_supply/usb/online'
s "G2  suspend counters present"      '[ -r /sys/kernel/debug/suspend_stats ] || [ -d /sys/power/suspend_stats ]'
s "G4  automatic suspend not masked"  'x=$(systemctl is-enabled sleep.target 2>/dev/null); [ -n "$x" ] && case $x in masked*) false;; esac'
s "G5  CPU scaling, both clusters"    '[ "$(ls -d /sys/devices/system/cpu/cpufreq/policy* | wc -l)" = 2 ]'
s "G6  cooling devices"               'cat /sys/class/thermal/cooling_device*/type | grep -qi cpu'
s "G7  GPU scaling"                   'ls /sys/class/devfreq | grep -qi "mali\|gpu"'
s "G9  sensor hub"                    '[ "$(ls -d /sys/bus/iio/devices/iio:device* | wc -l)" -ge 3 ]'
s "G10 GNSS device"                   '[ -c /dev/gnss_ipc ]'
s "G11 video codec, decode + encode"  '[ "$(grep -l mfc /sys/class/video4linux/*/name | wc -l)" -ge 2 ]'
s "G12 camera nodes"                  '[ -c /dev/video101 ] && [ -d /sys/class/camera/rear ]'
s "G13 Waydroid kernel parts"         '[ -c /dev/ashmem ] && [ -c /dev/fuse ] && [ -c /dev/net/tun ] && grep -q "binder" /proc/filesystems && grep -q overlay /proc/filesystems && iptables-legacy -t nat -L -n'
s "G14 microSD card"                  '[ -b /dev/mmcblk2 ]'
s "G16 torch and camera flash"        '[ -d /sys/class/leds/torch ] && [ -e /sys/class/camera/flash/rear_flash ]'
s "MEM compressed swap active"        'grep -q zram0 /proc/swaps'
s "RTC clock chip"                    '[ -e /sys/class/rtc/rtc0/time ]'
s "LOG no kernel faults"              'x=$(dmesg) && [ -n "$x" ] && ! echo "$x" | grep -a -q -E "Unable to handle|SError|Internal error|kernel BUG|Oops|blocked for more"'
for o in "S3 volume keys" "S6 speaker, earpiece, microphone" "S7 call both ways, SMS" "S8 Bluetooth music" "S9 charge from a wall charger" \
	"G6 long load, phone stays warm not hot" "G9 rotation, automatic brightness, screen off in a call" "G10 position outdoors" \
	"G11 film plays" "G12 pictures with every camera, focus, flash" "G13 Waydroid apps, sound, network, camera" "G14 card out and in" "G16 torch brightness against stock"; do echo "OWNER $o"; done
echo "parity: $p passed, $f failed, automatic part only"; [ $f = 0 ]
