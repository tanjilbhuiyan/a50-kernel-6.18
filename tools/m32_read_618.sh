#!/bin/bash
# Read the most recent 6.18 dump (BEGIN/END banners written by the a50_diag DSS readout) from the baseline's
# /proc/last_kmsg, redact named identifiers, save it.      tools/m32_read_618.sh PHONE_IP OUT_FILE [TEST_BOOT_IMG]
# With TEST_BOOT_IMG the dump's "Linux version" banner must equal the one inside that image (review M3-R3; exit 4 on a
# mismatch). Our reproducible builds share one banner, so this proves the kernel build line, not the exact image.
# The output is local evidence: only the named key=value identifiers and MAC addresses are redacted. Publish excerpts
# through the publication redaction pass (tools/m13/redact_raw.py), never this file as a whole.
set -euo pipefail
IP=${1:?usage: m32_read_618.sh PHONE_IP OUT_FILE [TEST_BOOT_IMG]}; OUTF=${2:?}; IMG=${3:-}
TMP=$(mktemp); trap 'rm -f "$TMP"' EXIT
ssh -o BatchMode=yes -o ConnectTimeout=20 -o HostKeyAlias=192.168.0.171 root@"$IP" 'cat /proc/last_kmsg' > "$TMP"
python3 -I - "$TMP" "$OUTF" "$IMG" <<'PY'
import sys,re
d=open(sys.argv[1],'rb').read()
b=d.rfind(b"===== A50 6.18 DMESG BEGIN"); e=d.find(b"===== A50 6.18 DMESG END", b if b>=0 else 0)
print("last_kmsg %d bytes; dumps in it: %d"%(len(d), d.count(b"===== A50 6.18 DMESG BEGIN")))
if b<0 or e<0: print("NO complete 6.18 dump found"); sys.exit(1)
t=d[b:e+len(b"===== A50 6.18 DMESG END =====")].replace(b'\0',b'').decode('latin1')+"\n"
pat=re.compile(r'((?:androidboot\.)?(?:serialno|ap_serial|em\.did|uniqueno|bt_?addr|wifi_?mac|macaddr|imei\w*|[\w.]*serial\w*)=)(\S+)',re.I)
t,n=pat.subn(lambda m: m.group(1)+"<redacted>",t)
t,m=re.subn(r'\b[0-9a-fA-F]{2}(?::[0-9a-fA-F]{2}){5}\b',"<mac>",t)
want=""
if sys.argv[3]:
    img=open(sys.argv[3],'rb').read()
    k=img.find(b"Linux version 6.18")
    want=img[k:img.index(b"\n",k) if b"\n" in img[k:k+600] else k+300].split(b"\0")[0].decode('latin1').strip() if k>=0 else ""
got=re.search(r'Linux version [^\n]*',t)
ident=("identity: dump banner matches the test image" if want and got and got.group(0).strip()==want else
       "identity: NO banner in test image" if sys.argv[3] and not want else
       "identity: DUMP BANNER DIFFERS from the test image" if want else "identity: not checked (no test image given)")
open(sys.argv[2],'w').write("# 6.18 dump read back from /proc/last_kmsg; local evidence, not for publication as a whole\n"
                            "# redacted: %d named key=value identifiers, %d MAC addresses; other text unfiltered\n# %s\n"%(n,m,ident)+t)
print("saved %s: %d bytes; header: %s; %s"%(sys.argv[2],len(t),t.splitlines()[0][:80],ident))
if "DIFFERS" in ident or "NO banner" in ident: sys.exit(4)
PY
