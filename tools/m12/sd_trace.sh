#!/bin/bash
# M15.3: trace microSD requests during a read (root, read-only on the card). Trace copy in /run/mmc-trace.txt.
T=/sys/kernel/tracing; [ -d $T/events ] || T=/sys/kernel/debug/tracing; ls $T/events/mmc 2>&1 | tr '\n' ' '; echo
B=/sys/kernel/debug/mmc0; ls $B | tr '\n' ' '; echo; grep -E "13550000|dw-mci" /proc/interrupts | tr -s ' ' | cut -c1-90
echo "FORCE_CLK_STOP $(busybox devmem 0x135500b0 32) CLKSEL $(busybox devmem 0x1355009c 32) TMOUT $(busybox devmem 0x13550014 32)"
echo 0 > $T/tracing_on; echo > $T/trace; echo 8192 > $T/buffer_size_kb; echo 1 > $T/events/mmc/enable; echo 1 > $T/tracing_on
R() { dmesg | grep -a -c 'slot req [34]00000Hz'; }
r=$(R); echo 1 > /proc/sys/vm/drop_caches; busybox dd if=/dev/mmcblk0 of=/dev/null bs=1M count=2500 skip=5000 2>/dev/null & p=$!
last=0; for i in $(seq 160); do sleep 0.25; n=$(awk '$3=="mmcblk0"{print $6}' /proc/diskstats)
 if [ "$n" = "$last" ]; then s=$((s+1)); else s=0; fi; last=$n
 if [ "$s" = 4 ] && [ -z "$d" ]; then d=1; echo "== stalled 1 s at $(cut -d' ' -f1 /proc/uptime)"; cat $B/regs 2>/dev/null; echo "RINTSTS $(busybox devmem 0x13550044 32) MINTSTS $(busybox devmem 0x13550040 32) STATUS $(busybox devmem 0x13550048 32) CLKENA $(busybox devmem 0x13550010 32) CMD $(busybox devmem 0x1355002c 32) ARG $(busybox devmem 0x13550028 32) BYTCNT $(busybox devmem 0x13550020 32) TCBCNT $(busybox devmem 0x1355005c 32) TBBCNT $(busybox devmem 0x13550060 32) FCS $(busybox devmem 0x135500b0 32)"; cat $B/req 2>/dev/null; fi
 [ -n "$d" ] && [ "$s" = 0 ] && break; kill -0 $p 2>/dev/null || break; done
sleep 1; echo 0 > $T/tracing_on; echo 0 > $T/events/mmc/enable; kill $p 2>/dev/null
cp $T/trace /run/mmc-trace.txt; echo > $T/trace; echo "resets $(($(R)-r)) lines $(wc -l < /run/mmc-trace.txt)"
grep mmc_request /run/mmc-trace.txt | awk '{for(i=1;i<=NF;i++)if($i ~ /^[0-9]+[.][0-9]+:$/)t=$i+0; if(p&&t-p>0.3)print "GAP " t-p "\n B " l "\n A " $0; p=t; l=$0}' | cut -c1-620 | head -14
echo "== errors"; grep mmc_request_done /run/mmc-trace.txt | grep -E "(cmd|stop|data)_err=-[0-9]+" | sed -E 's/.*mmc_request_done: //' | cut -c1-330 | head -6; awk '/dmesg/{}' /dev/null; dmesg | tail -4 | cut -c1-120
