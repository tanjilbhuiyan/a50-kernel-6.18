#!/bin/sh
# snd.sh: plays silence and looks whether the sound chip answers; PASS needs real playing time and no timeout
P="sudo -u phablet env XDG_RUNTIME_DIR=/run/user/32011"; m="A50SND $$"; echo "$m" > /dev/kmsg
a=$(date +%s%N); $P timeout 12 sh -c "head -c 1152000 /dev/zero | pacat --raw --rate=48000 --channels=2 --format=s16le"; r=$?; $P pactl list short sinks | grep primary | awk '{print "sink",$NF}'
sleep 1; b=$(date +%s%N); t=$(dmesg | sed "1,/$m/d" | grep -cE "Transaction timeout|callbacks suppressed|calliope suspend time out|SYSMMU|FAULT"); all=$(dmesg | grep -cE "Transaction timeout")
trig=$(dmesg | sed "1,/$m/d" | grep -c "rdma_trigger"); echo "SOUND rc=$r ms=$(((b-a)/1000000)) trigger=$trig errors=$t since_start=$all"
[ $r = 0 ] && [ $t = 0 ] && [ $trig -gt 0 ] && echo SOUND PASS || echo SOUND FAIL
s=""; bad=0; for d in G2D:0x11864044 MFC:0x118640a4 ISP:0x11864084 CAM:0x11864024; do v=$(busybox devmem ${d#*:}); s="$s ${d%:*}=$v"; case $v in 0x001C0000) ;; *) bad=1;; esac; done
echo "BLOCKS$s failed=$(dmesg | grep -cE "Power domain .* failed")"; [ $bad = 0 ] && echo BLOCKS OFF PASS || echo BLOCKS OFF FAIL
