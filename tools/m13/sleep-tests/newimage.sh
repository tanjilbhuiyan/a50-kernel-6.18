#!/bin/bash
# newimage.sh NEW PREV "text" [sleep]: prepare, build and flash one image from the committed kernel tree (PREV = last tag; "sleep" = sleep test tree)
B=/home/bs01808/Development/RnD/ubuntu-touch/a50-kernel-6.18; SP=/tmp/claude-1001/s/794689561103/scratchpad; N=$1 P=$2 M="$1: $2 + $3"; TREE=src/m17/lts-kernel; [ "$4" = sleep ] && TREE=src/m13/sleep70-kernel
cd $B || exit 1; pgrep -f "^python3 .*build_rve.py" && { echo "a build is running"; exit 1; }; [ -z "$(git -C $TREE status --porcelain)" ] || { echo "$TREE is not committed"; exit 1; }
[ ! -e src/m10/$N-out ] || { echo "$N exists"; exit 1; }
cp tools/review/build_rve.py $SP/build_rve.before-$N; python3 -I $SP/addtag.py $N $P XTXTX && sed -i "s/^$N: .*XTXTX.*/$M./" tools/review/build_rve.py && chmod --reference=tools/m12/collect_rwt.sh tools/m12/collect_$N.sh || exit 1
python3 -I - $N "$4" <<'P' || exit 1
import re,sys
N,sleep=sys.argv[1:]; p='tools/review/build_rve.py'; s=open(p).read()
def put(line,on):  # the tag belongs into exactly the lists of its kernel tree
    m=re.search(line,s); assert m,line
    tags=[t for t in re.findall(r'"(\w+)"',m[1]) if t!=N]+([N] if on else [])
    return s[:m.start(1)]+', '.join(f'"{t}"' for t in tags)+s[m.end(1):]
s=put(r'"a50-6\.18\.70-sleeptest"\) if TAG in \(([^)]*)\)',sleep=='sleep')
s=put(r'\("src/m17/lts-kernel", "a50-6\.18\.70"\) if TAG in \(([^)]*)\)',sleep!='sleep')
s=put(r'\nif TAG in \(([^)]*)\):  # the kernel feeds the watchdog',sleep!='sleep')
compile(s,p,'exec'); open(p,'w').write(s)
P
[ "$PREPARE" = 1 ] && { echo prepared; exit 0; }
( python3 -I tools/review/build_rve.py $N; echo "build rc=$?" ) > $SP/build-$N.log 2>&1
grep -q "build rc=0" $SP/build-$N.log || { echo "$N build failed" | tee $SP/build_$N.log; grep -E " error:" $SP/build-$N.log | head -5; tail -3 $SP/build-$N.log; exit 1; }
python3 -I $SP/finish_new.py $N $P $TREE "$M" > $SP/build_$N.log 2>&1 || { cat $SP/build_$N.log; echo failed >> $SP/build_$N.log; exit 1; }
diff <(grep CONFIG src/m10/$P-out/.config | grep -v INITRAMFS_SOURCE) <(grep CONFIG src/m10/$N-out/.config | grep -v INITRAMFS_SOURCE) | grep '^[<>]' | tr '\n' ' ' | cut -c1-500; echo
[ "$BUILD_ONLY" = 1 ] || { timeout 420 bash $SP/flyk.sh $N > $SP/fl-$N.log 2>&1; cut -c1-160 $SP/fl-$N.log; }
