#!/usr/bin/env python3
"""Quick check of the repository, on every push and by hand: python3 -I tools/check_repo.py [--source]

Locked inputs unchanged, no private data in the published files, links in the documents work, scripts parse.
--source also downloads the base kernel (about 300 MB), applies all patches and compares the source tree.
It does not build the kernel (tools/reproduce_a50.py) and cannot say whether the phone starts.
"""
import ast
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOCK = json.loads((ROOT / 'reproduce/current/sources.lock.json').read_text())
files = subprocess.run(['git', '-C', str(ROOT), 'ls-files', '-z'], check=True, capture_output=True,
                       text=True).stdout.split('\0')[:-1]
problems = []

for name, want in LOCK['tracked_inputs'].items():
    path = ROOT / name
    if not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest() != want:
        problems.append(f'{name}: not the file that sources.lock.json names')
on_disk = sorted(f'patches/{p.name}' for p in (ROOT / 'patches').glob('[0-9]*.patch'))
if on_disk != LOCK['patches']:
    problems.append('patches/: the list differs from sources.lock.json')

# Values that belong to one phone or one network. Zero and test addresses are allowed.
MAC = re.compile(r'(?<![0-9a-f:])(?:[0-9a-f]{2}:){5}[0-9a-f]{2}(?![0-9a-f:])', re.I)
PRIVATE = {
    'serial number': re.compile(r'androidboot\.(?:serialno|ap_serial|em\.did)=(?!0x0+\b|<|\*|X|REDACTED)[0-9A-Za-z]{6,}'),
    'IMEI': re.compile(r'\bimei\w*\s*[=:]\s*\d{14,15}\b', re.I),
    'network name': re.compile(r'^\s*(?:ssid|psk|wpa-psk)=(?!<|\*|\$|")\S+', re.I | re.M),
    'key': re.compile(r'-----BEGIN (?:RSA |OPENSSH |EC )?PRIVATE KEY'),
}
link = re.compile(r'\[[^\]]*\]\(([^)#\s]+)(?:#[^)]*)?\)')
known = {'.'} | set(files) | {str(d) for f in files for d in Path(f).parents}  # what a fresh clone has
for name in files:
    path = ROOT / name
    if not path.is_file():
        continue
    data = path.read_bytes()
    if b'\0' in data[:8192]:
        continue
    text = data.decode(errors='replace')
    for what, pattern in PRIVATE.items():
        for m in pattern.finditer(text):
            problems.append(f'{name}:{text.count(chr(10), 0, m.start()) + 1}: looks like a {what}')
    if not name.startswith(('reference/', 'patches/', 'reproduce/m6/')):
        for m in MAC.finditer(text):
            first = int(m[0][:2], 16)
            if not first & 2 and len(set(m[0].lower().split(':'))) > 2:
                problems.append(f'{name}:{text.count(chr(10), 0, m.start()) + 1}: looks like a MAC address')
    if name.endswith('.md') and not name.startswith('.agents/'):  # skills of others, unchanged
        for target in link.findall(text):
            if '://' not in target and not target.isdigit() and not target.startswith(('mailto:', '/')) and \
                    os.path.relpath(path.parent / target, ROOT).rstrip('/') not in known:
                problems.append(f'{name}: dead link {target}')
    if name.endswith('.py'):
        try:
            ast.parse(text)
        except SyntaxError as error:
            problems.append(f'{name}: {error}')
    elif name.startswith('tools/') and name.endswith('.sh'):
        done = subprocess.run(['bash', '-n', str(path)], capture_output=True, text=True)
        if done.returncode:
            problems.append(f'{name}: {done.stderr.strip().splitlines()[0]}')

if '--source' in sys.argv[1:]:
    with tempfile.TemporaryDirectory() as tmp:
        git = lambda *a: subprocess.run(['git', '-C', tmp, *a], check=True, capture_output=True, text=True).stdout.strip()
        base = next(p for p in LOCK['projects'] if p['path'] == 'common')
        git('init', '-q')
        git('fetch', '-q', '--depth=1', base['url'], base['revision'])
        git('read-tree', 'FETCH_HEAD')
        git('apply', '--cached', '--whitespace=nowarn', *(str(ROOT / name) for name in LOCK['patches']))
        tree = git('write-tree')
        if tree != LOCK['kernel_tree']:
            problems.append(f'patched source is {tree}, not the tested {LOCK["kernel_tree"]}')
        else:
            print(f'{len(LOCK["patches"])} patches give the tested source {tree}')

for line in problems:
    print('::error::' + line if 'GITHUB_ACTIONS' in os.environ else 'PROBLEM ' + line)
print(f'{len(files)} files, {len(problems)} problems')
sys.exit(bool(problems))
