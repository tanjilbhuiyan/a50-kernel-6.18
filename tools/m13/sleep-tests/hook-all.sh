# the fast cluster as stock leaves it: cores off in ascending order, then sequencer option bit 4 cleared (cluster1_off of cal-if)
for c in 4 5 6 7; do f=/sys/devices/system/cpu/cpu$c/online; chmod 644 $f; echo 0 > $f; done; o=$(cat /sys/devices/system/cpu/online)
[ "$o" = 0-3 ] || { echo "HOOK FAILED: online $o"; exit 1; }  # Android keeps the switches read-only in the first minute
busybox devmem 0x118624a8 32 0x1; sleep 0.3; echo "hook: online $o, 24a4 $(busybox devmem 0x118624a4) 24a8 $(busybox devmem 0x118624a8)"
P=/sys/module/exynos9610_sleep/parameters; echo 0x0650,0xffe27bf3 > $P/poke; echo 0 > $P/usb_on; echo "hook: poke $(cat $P/poke) usb_on $(cat $P/usb_on)"
