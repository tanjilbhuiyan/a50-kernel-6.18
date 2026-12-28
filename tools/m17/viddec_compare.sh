# M17.3, on the phone as root: decode FILE several times with CODEC and compare every picture with the reference hashes.
# viddec_compare.sh FILE REFHASH CODEC MODE RUNS   (files in /data/local/tmp of the Android container, REFHASH from the software decoder)
D=/android/data/local/tmp; T=/data/local/tmp; bad=0; n0=$(dmesg | grep -cE "FAULT occ|Oops|SError|Unhandled fault")
for i in $(seq 1 $5); do
 r=$(timeout 25 lxc-attach -n android -- $T/viddec $T/$1 $3 $4 $T/cmp.txt </dev/null | grep -E "^(PASS|FAIL)")
 c=$(awk 'NR==FNR{h[$2]=$3;t++;next}{n++; if(h[$2]==$3)g++} END{print g+0"/"t; exit !(g==t && n==t)}' $D/$2 $D/cmp.txt) || bad=$((bad+1))
 echo "$4 run $i: ${r%% *}, right pictures $c, ${r##*, }"; case $r in PASS*) ;; *) bad=$((bad+1));; esac
done
f=$(( $(dmesg | grep -cE "FAULT occ|Oops|SError|Unhandled fault") - n0 )); rm -f $D/cmp.txt
[ $bad = 0 ] && [ $f = 0 ] && echo "COMPARE PASS $1 $3 $4" || echo "COMPARE FAIL $1 $3 $4 bad=$bad faults=$f"
