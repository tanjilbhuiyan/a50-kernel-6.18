#!/bin/bash
# mk.sh ARGS: apmmark.py on the phone ("load" gets the routine) Build: clang --target=thumbv8m.base-none-eabi -c apmmark.S; ld.lld --image-base=0x9000 -Ttext=0x9800 -e 0; llvm-objcopy -O binary -j .text
SP=/tmp/claude-1001/s/794689561103/scratchpad; a="$*"; [ "$1" = load ] && a="load $(xxd -p $SP/apmmark.bin | tr -d '\n') $2"
timeout 20 bash $SP/p.sh "cat > /run/apmmark.py; python3 -I /run/apmmark.py $a" < $SP/apmmark.py
