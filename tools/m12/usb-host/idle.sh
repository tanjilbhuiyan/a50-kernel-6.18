# is the idle host controller alive? frame counter and status, with and without root hub sleep
O=/run/a50-idle.txt; exec > $O 2>&1; M=/sys/kernel/debug/usb/13200000.usb/mode; trap 'echo device > $M; echo END' EXIT; X=/sys/kernel/debug/usb/xhci/xhci-hcd.1.auto
for t in sleep awake sleep awake; do n=$(dmesg | wc -l); echo host > $M; sleep 0.5; [ $t = awake ] && for u in usb1 usb2; do echo on > /sys/bus/usb/devices/$u/power/control; done
 for i in 1 2 3; do sleep 1.5; echo "$t $(cat /sys/bus/usb/devices/usb1/power/runtime_status) $(grep -hE 'USBCMD|USBSTS|MFINDEX' $X/reg-op $X/reg-runtime | tr '\n' ' ')$(cut -c1-60 $X/ports/port01/portsc)"; done
 echo device > $M; sleep 1.5; echo "$t halt failed: $(dmesg | tail -n +$((n+1)) | grep -c 'Host halt failed')"; done
