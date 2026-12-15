#!/bin/bash
# Build the CONFIG_EXTRA_FIRMWARE_DIR for M16 images (m16e on): the ACPM FVP plugin (M14.2) plus the CHUB bootloader
# and A50 hub OS that the stock 4.14 kernel builds in (firmware/Makefile fw-external-$(CONFIG_SENSORS_SSP*); the stock
# boot.img kernel carries both blobs byte-identical). Same conversion as 4.14 (cmd_ihex: objcopy -Iihex -Obinary).
set -euo pipefail
cd "$(dirname "$0")/../.."
out=src/m16/firmware
src=src/samsung-a50-4.14-aa17rf2/firmware/sensorhub
mkdir -p "$out/sensorhub"
cp src/m14/acpm-firmware/exynos9610_acpm_fvp.fw "$out/"
objcopy -Iihex -Obinary "$src/shub_bl.fw.ihex" "$out/sensorhub/shub_bl.fw"
objcopy -Iihex -Obinary "$src/shub_exynos9610_a50.fw.ihex" "$out/sensorhub/shub_exynos9610_a50.fw"
(cd "$out" && sha256sum -c) <<'EOF'
8f71dccbd234d6380951bfc0e84e9309054bf5acc97738a4f49279e320691219  exynos9610_acpm_fvp.fw
f557ce69d0bc586312b7140aa88c47679d9766fedb4709a3e2ef14742dc456b7  sensorhub/shub_bl.fw
237ac75e967c53185ade8f0108fc8350ed332730fd244b1c100b94e2fd4544d5  sensorhub/shub_exynos9610_a50.fw
EOF
