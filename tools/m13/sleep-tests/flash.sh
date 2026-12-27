#!/bin/bash
# flash.sh TAG: chain.sh test TAG (stay on 6.18), then the general check; reports a crash (phone back in Download mode) at once
T=$1; B=/home/bs01808/Development/RnD/ubuntu-touch/a50-kernel-6.18; SP=/tmp/claude-1001/s/794689561103/scratchpad; P="bash $SP/p.sh"; R=$B/src/m12/$T-raw
[ ! -e $R/run.txt ] || { echo "$T already ran"; exit 1; }
timeout 40 $P -n 'sync; systemctl stop media-phablet.mount; echo stop rc=$?; mount | grep mmcblk2p1; sync'
CHAIN_STAY=1 timeout 400 env -C $B tools/m13/chain.sh test $T 10.15.19.82 & C=$!
while [ -d /proc/$C ]; do
  if grep -q "heimdall exit status 0" $R/run.txt 2>/dev/null; then
    [ -n "$S" ] || S=$SECONDS
    if [ $((SECONDS-S)) -ge 12 ] && lsusb | grep -q 04e8:685d; then echo "CRASH: back in Download mode $((SECONDS-S)) s after the flash"; pkill -P $C -f watch_ssh; pkill -P $(pgrep -P $C | head -1) 2>/dev/null; wait $C; exit 5; fi
  fi; sleep 1; done
wait $C; rc=$?; echo "chain rc=$rc"; [ $rc = 0 ] || exit $rc
timeout 100 $P 'sh -s' < $B/tools/m12/collect_$T.sh > $R/live.txt 2>&1; echo "collect rc=$?"; cut -c1-200 $R/live.txt | grep -viE "ssid|([0-9a-f]{2}:){5}"
timeout 20 $P -n dmesg > $R/dmesg.txt
