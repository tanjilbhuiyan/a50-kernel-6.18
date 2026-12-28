# screen-off current without any login meanwhile: 45 s as it is, 45 s with the two restarting vendor services stopped
O=/run/a50-quiet.txt; rm -f $O; exec > $O 2>&1; G=$(command -v getprop || echo /system/bin/getprop); I=$(lxc-info -n android -pH 2>/dev/null | head -1)
A() { lxc-attach -n android -- "$@"; }
trap 'python3 -I /run/chg.py on; A /system/bin/setprop ctl.start wlbtd; A /system/bin/setprop ctl.start secure_storage; echo END' EXIT
python3 -I /run/chg.py off
dark() { n=0; for i in $(seq 40); do [ "$(cat /sys/class/graphics/fb0/blank)" = 4 ] && n=$((n+1)) || n=0; [ $n -ge 8 ] && return 0; sleep 1; done; return 1; }
m() { dark || echo "not dark"; s=""; for i in $(seq 9); do sleep 5; s="$s $(($(cat /sys/class/power_supply/battery/current_now)/-1000))"; done; echo "$1 blank=$(cat /sys/class/graphics/fb0/blank) mA:$s"; }
m "as is"; A /system/bin/setprop ctl.stop wlbtd; A /system/bin/setprop ctl.stop secure_storage; m "two services stopped"
dmesg | grep -cE "SError|Unhandled fault|Oops:"
