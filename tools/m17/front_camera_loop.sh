# front camera until 2 failed captures or $1 photos; kernel messages of each failure are kept
N=$1; O=/run/a50-fcam; rm -rf $O; mkdir -p $O; f=0; i=0
while [ $i -lt $N ] && [ $f -lt 2 ]; do i=$((i+1)); M="fcam-$i-$(cut -d' ' -f1 /proc/uptime)"; echo "$M" > /dev/kmsg; sh /home/phablet/.a50cam/shot.sh 1 > $O/s 2>&1
 if grep -q "CAMSHOT PASS" $O/s; then echo "$i PASS $(grep -aoE 'then [0-9.]+ frames|failed captures [0-9]+' $O/s | tr '\n' ' ')" >> $O/sum; else f=$((f+1)); cp $O/s $O/fail-$i.txt; dmesg | sed "1,/$M/d" > $O/fail-$i.dmesg; echo "$i FAIL $(grep -a CAMSHOT $O/s | tail -2 | tr '\n' ' ')" >> $O/sum; fi
 [ $i = 1 ] && dmesg | sed "1,/$M/d" > $O/good.dmesg; done; echo END >> $O/sum
