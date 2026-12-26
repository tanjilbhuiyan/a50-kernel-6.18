#!/bin/bash
# Runs the kernel's own IOVA allocator (drivers/iommu/iova.c) on the host with the three layouts tried for the codec firmware.
set -e; K=${1:?kernel tree}; H=$(cd "$(dirname "$0")" && pwd); W=$(mktemp -d); trap 'rm -r "$W"' EXIT
sed -n '/^static struct rb_node \*$/,/^static struct kmem_cache \*iova_cache;/p' "$K/drivers/iommu/iova.c" | sed '$d' > "$W/extracted.h"
sed -n '/^static int$/,/^EXPORT_SYMBOL_GPL(reserve_iova)/p' "$K/drivers/iommu/iova.c" | sed '/EXPORT/d' > "$W/reserve.h"
gcc -w -O1 -fsanitize=address,undefined -I"$W" -I"$K/tools/include" -o "$W/t" "$H/iova_model.c" "$K/tools/lib/rbtree.c"
ASAN_OPTIONS=detect_leaks=0 "$W/t"
