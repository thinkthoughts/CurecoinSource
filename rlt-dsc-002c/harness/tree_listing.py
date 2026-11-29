#!/usr/bin/env python3
"""RLT-DSC-002c K1 — Git-version-independent tree listing.

Produces exactly the bytes of
    git ls-tree -r <rev> --format='%(objectname) %(path)'
(Git >= 2.36) using only `git ls-tree -r -z`, which older Git supports.
Paths are rendered with Git's default C-style quoting (core.quotePath=true):
a path is wrapped in double quotes when it contains a control byte, '"', '\\',
DEL or any byte >= 0x80; \\a \\b \\t \\n \\v \\f \\r \\" \\\\ escapes and 3-digit octal
for the rest (git quote.c, quote_c_style).

Fail closed: any git error, unparsable record, or empty listing raises; the
script then writes nothing and exits non-zero.
Usage: tree_listing.py [--repo DIR] REV          -> listing on stdout
       tree_listing.py [--repo DIR] --sha256 REV -> hex digest and line count
"""
import argparse, hashlib, subprocess, sys

ESC = {7: "a", 8: "b", 9: "t", 10: "n", 11: "v", 12: "f", 13: "r", 34: '"', 92: "\\"}

def needs_quote(b): return b < 0x20 or b in (34, 92) or b >= 0x7f

def quote_path(raw: bytes) -> bytes:
    if not any(needs_quote(b) for b in raw): return raw
    out = bytearray(b'"')
    for b in raw:
        if b in ESC: out += b"\\" + ESC[b].encode()
        elif needs_quote(b): out += b"\\%03o" % b
        else: out.append(b)
    return bytes(out + b'"')

def listing(repo: str, rev: str) -> bytes:
    p = subprocess.run(["git", "-C", repo, "ls-tree", "-r", "-z", rev], capture_output=True)
    if p.returncode != 0:
        raise RuntimeError(f"git ls-tree failed ({p.returncode}): {p.stderr.decode(errors='replace').strip()}")
    recs = p.stdout.split(b"\0")
    if recs[-1] != b"": raise RuntimeError("listing not NUL-terminated")
    lines = []
    for r in recs[:-1]:
        meta, sep, path = r.partition(b"\t")
        fields = meta.split(b" ")
        if not sep or len(fields) != 3 or not path: raise RuntimeError(f"unparsable record {r[:80]!r}")
        mode, typ, oid = fields
        if len(oid) not in (40, 64) or any(c not in b"0123456789abcdef" for c in oid):
            raise RuntimeError(f"bad object id {oid!r}")
        lines.append(oid + b" " + quote_path(path) + b"\n")
    if not lines: raise RuntimeError("empty tree listing")
    return b"".join(lines)

def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--repo", default="."); ap.add_argument("--sha256", action="store_true")
    ap.add_argument("rev"); a = ap.parse_args()
    try:
        data = listing(a.repo, a.rev)
    except Exception as ex:
        print(f"tree_listing: FAIL {ex}", file=sys.stderr); sys.exit(1)
    if a.sha256: print(hashlib.sha256(data).hexdigest(), data.count(b"\n"))
    else: sys.stdout.buffer.write(data)

if __name__ == "__main__":
    main()
