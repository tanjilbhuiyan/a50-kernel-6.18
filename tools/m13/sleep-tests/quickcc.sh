# quickcc.sh BUILDDIR DIR OUTDIR FILE...: compile files with the flags of the last build, output outside of the build folder
O=$1 D=$2 T=$3; shift 3; mkdir -p $T; cd $O || exit 1; pids=
for f in "$@"; do base=$f; [ -f $D/.$f.o.cmd ] || base=s5p_mfc_dec
 c=$(sed -n '1s/^[^:]*:= //p' $D/.$base.o.cmd | sed 's/ ; .*//' | sed "s#-Wp,-MMD,[^ ]*##; s#$base\.o#$f.o#g; s#$base\.c#$f.c#g; s#-o $D/#-o $T/#; s#s5p_mfc_dec\"#$f\"#g")
 ( eval "$c" > $T/$f.log 2>&1; echo "$f rc=$?"; head -30 $T/$f.log ) & pids="$pids $!"; done; wait $pids
