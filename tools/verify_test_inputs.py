#!/usr/bin/env python3
"""Verify the exact images a test is about to flash (review M3-R1, M2-R4).

usage: verify_test_inputs.py FILE [FILE...]        (run from the repository root)

A file passes only if a pinned record names it with the same size and SHA-256:
  - a build record reference/*/*-build-results.json ({"files": {path: {"size", "sha256"}}}), or
  - a SHA256SUMS file in the same directory ("<sha256>  <name>"), or
  - reference/pinned-test-inputs.sha256 ("<sha256>  <repo-relative path>  note").
Exit 0 when every file is pinned and matches; 1 on any mismatch, missing file or unpinned file. Prints one line per
file naming the record that pins it.
"""
import hashlib
import json
from pathlib import Path
import sys


def sha256(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def records():
    for rec in sorted(Path("reference").glob("*/*-build-results.json")):
        try:
            files = json.loads(rec.read_text()).get("files", {})
        except (ValueError, AttributeError):
            continue
        for name, want in files.items():
            if isinstance(want, dict) and "sha256" in want:
                yield rec, Path(name), want


def main(args):
    if not args:
        raise SystemExit(__doc__)
    pinned = {}
    for rec, name, want in records():
        pinned.setdefault(name, []).append((rec, want))
    ok = True
    for arg in args:
        path = Path(arg)
        if not path.is_file():
            print(f"FAIL  {arg}: missing")
            ok = False
            continue
        digest, size = sha256(path), path.stat().st_size
        hits = [(rec, w) for rec, w in pinned.get(path, []) + pinned.get(Path(path.as_posix()), [])]
        extra = Path("reference/pinned-test-inputs.sha256")
        if extra.is_file():
            for line in extra.read_text().splitlines():
                parts = line.split()
                if len(parts) >= 2 and not line.startswith("#") and Path(parts[1]) == path:
                    hits.append((extra, {"sha256": parts[0], "size": size}))
        sums = path.parent / "SHA256SUMS"
        if sums.is_file():
            for line in sums.read_text().splitlines():
                parts = line.split()
                if len(parts) == 2 and Path(parts[1].lstrip("*")).name == path.name:
                    hits.append((sums, {"sha256": parts[0], "size": size}))
        if not hits:
            print(f"FAIL  {arg}: not pinned by any build record or SHA256SUMS ({digest[:16]}…)")
            ok = False
        elif any(w["sha256"] == digest and w.get("size", size) == size for _, w in hits):
            rec = next(r for r, w in hits if w["sha256"] == digest)
            print(f"ok    {arg} {digest[:16]}… pinned by {rec}")
        else:
            print(f"FAIL  {arg}: {digest[:16]}… does not match its record ({hits[0][0]})")
            ok = False
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
