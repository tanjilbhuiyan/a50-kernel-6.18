#!/bin/sh
# snd.sh: plays silence; PASS needs an advancing hardware position during the playback and no timeout
P="sudo -u phablet env XDG_RUNTIME_DIR=/run/user/32011"; m="A50SND $$"; echo "$m" > /dev/kmsg
hp() { sed -n 's/^hw_ptr *: //p' /proc/asound/card0/pcm*p/sub0/status | sort -n | tail -1; }
(sleep 3; x=$(hp); sleep 1; y=$(hp); echo "$(( ${y:-0} - ${x:-0} ))" > /run/a50snd) &
a=$(date +%s%N); $P timeout 12 sh -c "head -c 1152000 /dev/zero | pacat --raw --rate=48000 --channels=2 --format=s16le"; r=$?; $P pactl list short sinks | grep primary | awk '{print "sink",$NF}'
sleep 1; b=$(date +%s%N); t=$(dmesg | sed "1,/$m/d" | grep -vE "(kauditd_printk_skb|binder[a-z_]*): [0-9]+ callbacks" | grep -cE "Transaction timeout|callbacks suppressed|calliope suspend time out|SYSMMU|FAULT"); all=$(dmesg | grep -cE "Transaction timeout")
trig=$(dmesg | sed "1,/$m/d" | grep -c "rdma_trigger"); adv=$(cat /run/a50snd 2>/dev/null); rm -f /run/a50snd; echo "SOUND rc=$r advance=$adv ms=$(((b-a)/1000000)) trigger=$trig errors=$t since_start=$all"
[ $r = 0 ] && [ $t = 0 ] && [ "${adv:-0}" -gt 40000 ] && echo SOUND PASS || echo SOUND FAIL
s=""; bad=0; for d in G2D:0x11864044 MFC:0x118640a4 ISP:0x11864084 CAM:0x11864024; do v=$(busybox devmem ${d#*:}); s="$s ${d%:*}=$v"; case $v in 0x001C0000) ;; *) bad=1;; esac; done
echo "BLOCKS$s failed=$(dmesg | grep -cE "Power domain .* failed")"; [ $bad = 0 ] && echo BLOCKS OFF PASS || echo BLOCKS OFF FAIL
