#!/usr/bin/env python3
"""chain.sh, check of the pinned inputs (review M3-R5): its own code on made-up files. Host only, no transport command is run."""
from pathlib import Path
import hashlib
import json
import re
import subprocess
import sys
import tempfile

text = (Path(__file__).resolve().parents[1] / "m13/chain.sh").read_text()
call, code = re.search(r'python3 -I - ("\$tag"[^<]*) <<\'PY\'\n(.*?)\nPY\n', text, re.S).groups()
assert text.index("python3 -I - \"$tag\"") < text.index("      to_download \"$ip\"\n")  # before the phone is touched
names = {"$boot": "src/m10/boot-t.img", "$dt": "src/m10/dt-t.img", "$TDTBO": "reference/dt-6.18/images/dtbo.img", "$col": "tools/m12/collect_t.sh"}
args = ["t"] + [names[a] for a in re.findall(r'"([^"]+)"', call)[1:]]
assert set(args[1:]) == set(names.values())
bad = 0
with tempfile.TemporaryDirectory() as t:
    for case in ["complete", "changed", *names.values()]:
        files = {}
        for n in names.values():
            (Path(t) / n).parent.mkdir(parents=True, exist_ok=True)
            (Path(t) / n).write_text(n)
            if n != case:
                files[n] = {"size": len(n), "sha256": hashlib.sha256(n.encode()).hexdigest()}
        if case == "changed":
            (Path(t) / names["$dt"]).write_text(names["$dt"].upper())
        record = Path(t) / "reference/m13-power/t-inputs.json"
        record.parent.mkdir(parents=True, exist_ok=True)
        record.write_text(json.dumps({"files": files}))
        ok = subprocess.run([sys.executable, "-I", "-c", code, *args], cwd=t, capture_output=True).returncode == 0
        good = ok == (case == "complete")
        bad += not good
        print("PASS" if good else "FAIL", f"{case}: {'accepted' if ok else 'rejected'}")
sys.exit(bad and 1)
