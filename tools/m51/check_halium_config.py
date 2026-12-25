#!/usr/bin/env python3
"""Check a resolved .config against the Halium checker's requests (review M5-R2).

  check_halium_config.py DOTCONFIG [CHECKER] [FLAGS] [CONTRACT]

Defaults: reference/halium-check-kernel-config.sh, tools/m51/halium.flags, tools/m51/halium-6.18-contract.tsv.
Requests: every CONFIGS_ON/OFF/EQ entry of the checker (renamed ones through the generator's flags) and every flag in
halium.flags. A request the resolved config does not meet passes only with a contract line; contract lines for
requests that are met are reported as stale. Exit 0 = every request met or dispositioned, 1 = not.
"""
import os
import re
import sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
dot = sys.argv[1]
checker = sys.argv[2] if len(sys.argv) > 2 else os.path.join(REPO, "reference/halium-check-kernel-config.sh")
flagsf = sys.argv[3] if len(sys.argv) > 3 else os.path.join(REPO, "tools/m51/halium.flags")
contractf = sys.argv[4] if len(sys.argv) > 4 else os.path.join(REPO, "tools/m51/halium-6.18-contract.tsv")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_halium_flags import MAP, checker_list  # noqa: E402

cfg = {}
for line in open(dot):
    m = re.match(r"CONFIG_(\w+)=(.*)", line)
    if m:
        cfg[m.group(1)] = m.group(2)
contract = {}
for line in open(contractf):
    if line.strip() and not line.startswith("#"):
        sym, disp, ev = line.rstrip("\n").split("\t")
        contract[sym] = (disp, ev)

text = open(checker).read()
req = {}                                    # symbol -> wanted value ('y' = y or m, 'n', or an exact value)
for c in checker_list(text, "CONFIGS_ON"):
    req[c[7:]] = "y"
for c in checker_list(text, "CONFIGS_OFF"):
    req[c[7:]] = "n"
for c in checker_list(text, "CONFIGS_EQ"):
    k, v = c[7:].split("=", 1)
    req[k] = v.replace('\\"', '"')
for f in open(flagsf).read().split("\n"):
    if f.startswith("-e "):
        req[f[3:]] = "y"
    elif f.startswith("-d "):
        req[f[3:]] = "n"
    elif f.startswith("--set-str "):
        k, v = f[10:].split(" ", 1)
        req[k] = '"%s"' % v


def met(sym, want):
    have = cfg.get(MAP.get(sym, sym))
    if want == "y":
        return have in ("y", "m")
    if want == "n":
        return have in (None, "n")
    return have == want


unmet = [s for s in sorted(req) if not met(s, req[s])]
bad = [s for s in unmet if s not in contract]
stale = [s for s in sorted(contract) if s in req and met(s, req[s])]
unknown = [s for s in sorted(contract) if s not in req]
by = {}
for s in unmet:
    if s in contract:
        by.setdefault(contract[s][0], []).append(s)
print(f"{dot}: {len(req)} requests, {len(req) - len(unmet)} met, {len(unmet) - len(bad)} dispositioned, {len(bad)} NOT MET")
for d in sorted(by):
    print(f"  {d}: {' '.join(by[d])}")
for s in bad:
    print(f"  NOT MET, no contract line: {s} want {req[s]} have {cfg.get(MAP.get(s, s))}")
for s in stale:
    print(f"  stale contract line (now met): {s}")
for s in unknown:
    print(f"  contract line for a symbol nobody requests: {s}")
sys.exit(1 if bad or stale or unknown else 0)
