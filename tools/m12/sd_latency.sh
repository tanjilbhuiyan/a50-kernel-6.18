#!/bin/bash
# M15.3: latency of every microSD read during a sequential read (root, read-only on the card).
# usage: sd_latency.sh OFFSET_MB SECONDS [SAMPLE_PHASE 0-7: written to CLKSEL64 first, lost at the next card set-up]
D=$(basename /sys/devices/platform/soc@0/13550000.mmc/mmc_host/mmc*/mmc*:*/block/mmcblk*)	# mmcblk0, from rvv on mmcblk2
T=/sys/kernel/tracing; C=0x135500a8
busybox dd if=/dev/$D of=/dev/null bs=1M count=1 skip=$1 2>/dev/null	# wake the card
if [ -n "$3" ]; then v=$(busybox devmem $C 32); busybox devmem $C 32 $(( (v & ~7) | $3 )); fi
echo "CLKSEL64 $(busybox devmem $C 32) CDTHRCTL $(busybox devmem 0x13550100 32) TMOUT $(busybox devmem 0x13550014 32) FIFOTH $(busybox devmem 0x1355004c 32)"
echo 0 > $T/tracing_on; echo > $T/trace; echo 8192 > $T/buffer_size_kb; echo 1 > $T/events/mmc/enable; echo 1 > /proc/sys/vm/drop_caches; echo 1 > $T/tracing_on
n=$(timeout $2 busybox dd if=/dev/$D bs=1M count=3000 skip=$1 2>/dev/null | wc -c)
echo 0 > $T/tracing_on; echo 0 > $T/events/mmc/enable
awk '{t=0; for(i=1;i<=NF;i++) if($i ~ /^[0-9]+[.][0-9]+:$/) t=$i+0; if(!match($0,/mmc_request\[[0-9a-f]+\]/)) next; k=substr($0,RSTART,RLENGTH)}
/mmc_request_start/{s[k]=t} /mmc_request_done/&&/cmd_opcode=18 /{l=(t-s[k])*1000; e=/data_err=-110/; if(e){bad++; next}
 if(/_err=-/)oth++; if(l>m)m=l; b=l<20?"a <20":l<30?"b 20-30":l<50?"c 30-50":l<80?"d 50-80":l<115?"e 80-115":l<210?"f 115-210":l<400?"g 210-400":"h >400"; h[b]++; ok++}
END{printf "reads ok %d, timeouts %d, other errors %d, slowest ok %.1f ms\n",ok,bad,oth,m; for(b in h) print "  " b " ms: " h[b]}' $T/trace | sort
echo > $T/trace; echo 1408 > $T/buffer_size_kb; echo "$((n/1048576)) MB in $2 s, CLKSEL64 after $(busybox devmem $C 32)"
