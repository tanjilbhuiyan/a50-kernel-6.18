#!/bin/bash
# Owner present: M11.1 read-only stock reads (no flash, no writes). Raw output stays private in src/m11/m111-raw/;
# a redacted copy is published to reference/m11-modem/m111-stock-reads.txt.
set -u
ip=${1:?usage: run_m111_stock.sh STOCK_WIFI_IP}
raw=src/m11/m111-raw; mkdir -p "$raw"; chmod 700 "$raw"
[ ! -e "$raw/stock.txt" ] || { echo "refusing overwrite of $raw/stock.txt"; exit 1; }
timeout 300 ssh -o BatchMode=yes -o ConnectTimeout=8 root@"$ip" \
    'case "$(uname -r)" in 4.14.194*) ;; *) exit 1;; esac; cat > /run/collect_m111.sh && sh /run/collect_m111.sh; rm -f /run/collect_m111.sh' \
    < tools/m11/collect_m111_stock.sh > "$raw/stock.txt" 2>&1
echo "collector rc=$?"; grep -q '^M111_DONE$' "$raw/stock.txt" && echo "complete" || echo "INCOMPLETE"
python3 - "$raw/stock.txt" reference/m11-modem/m111-stock-reads.txt <<'PY'
import re, sys
s = open(sys.argv[1], errors='replace').read()
s = re.sub(r'(?<!\d)\d{14,20}(?!\d)', '<digits>', s)            # IMEI / IMSI / ICCID-like runs
s = re.sub(r'\+?\b\d{3}[ -]?\d{3,4}[ -]?\d{4}\b', '<number>', s)   # phone-number-like
s = re.sub(r'(?i)\b([0-9a-f]{2}:){5}[0-9a-f]{2}\b', '<mac>', s)
s = re.sub(r'\b192\.168\.\d{1,3}\.\d{1,3}\b', '<lan-ip>', s)
s = re.sub(r'(androidboot\.(?:serialno|ap_serial|em\.did)=)\S+', r'\1<redacted>', s)
open(sys.argv[2], 'w').write('\n'.join(l.rstrip() for l in s.splitlines()) + '\n')
print('published', sys.argv[2])
PY
