#!/bin/bash
# setup.sh: put the phone helpers into the scratch folder they expect (a laptop restart empties it)
SP=/tmp/claude-1001/s/794689561103/scratchpad; H=$(dirname "$(readlink -f "$0")"); mkdir -p $SP/pd; cp $H/* $SP/; cp $H/c.txt $SP/pd/c.txt
sed 's#sh /run/quiet.sh; ##' $H/realg.sh > $SP/realn.sh; ls $SP | wc -l
