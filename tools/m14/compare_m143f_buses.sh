#!/bin/sh
# On the running m143f image, lower each ACPM bus clock in turn and restore it.
set -eu
export LC_ALL=C
stage=$1
case "$(uname -r)" in 6.18*) ;; *) exit 1;; esac
case "$stage" in /run/m143f.*) ;; *) exit 1;; esac
grep -q '^M143F_DONE$' /run/m143f-live.txt
root=/sys/kernel/debug/clk
mif=$root/mif/clk_rate
int=$root/int/clk_rate
mif_high=2093000000
int_high=667000000
[ "$(cat "$mif")" = "$mif_high" ]
[ "$(cat "$int")" = "$int_high" ]
[ -w "$mif" ] && [ -w "$int" ]

set_rate() {
    printf '%s\n' "$2" > "$1" && [ "$(cat "$1")" = "$2" ]
}
restore() {
    result=0
    set_rate "$mif" "$mif_high" || result=1
    set_rate "$int" "$int_high" || result=1
    return "$result"
}
trap restore EXIT
trap 'exit 1' HUP INT TERM

sample() {
    printf '\n=== %s ===\n' "$1"
    timeout -k 3 25 sh "$stage/collect_m143f.sh" "$stage"
}

# Both intermediate levels are in the stock frequency tables. Change one
# domain per trial, preserving the other at its initial m143f request.
set_rate "$mif" 1014000000
sample mif-1014-int-667
set_rate "$mif" "$mif_high"
sleep 8

set_rate "$int" 400000000
sample mif-2093-int-400
set_rate "$int" "$int_high"
sleep 8

sample mif-2093-int-667-repeat
restore
trap - EXIT
printf 'M143F_BUS_TEST_DONE mif=%s int=%s\n' "$(cat "$mif")" "$(cat "$int")"
