#!/usr/bin/env python3
"""RLT-DSC-002b executable regression test for H5/H6.
Lean-evaluated decodeP, decodeStrict (RLT-DSC-002a), decodeP1 (H5 repair) and
V5Burn.classify versus independent Python implementations.
Usage: crosscheck_2b.py <lean dir>"""
import itertools, os, random, subprocess, sys, tempfile

def pad20(b): return b + [0] * (20 - len(b))
def encode(u):
    if len(u) > 64: return None
    if len(u) <= 16: return [pad20([67, 70, 65, 58] + u)]
    return [pad20([67, 70, 49 + i, 58] + u[16 * i:16 * i + 16]) for i in range((len(u) + 15) // 16)]
def strip(d):
    while d and d[-1] == 0: d = d[:-1]
    return d
def marker(p): return p[2] if len(p) > 2 else 0
def decodeP(ps):
    def pick(m):
        c = [p for p in ps if marker(p) == m]
        return strip(c[0][4:]) if len(c) == 1 else None
    if len(ps) == 1: u = pick(65)
    else:
        parts = [pick(49 + i) for i in range(len(ps))]
        u = None if any(x is None for x in parts) else sum(parts, [])
    if u is None: return None
    e = encode(u)
    return u if e is not None and sorted(e) == sorted(ps) else None
printable = lambda u: all(32 <= b <= 126 for b in u)
def decodeStrict(ps):
    u = decodeP(ps); return u if u is not None and printable(u) else None
def accepts(u): return len(u) > 0 and len(u) <= 64 and printable(u)
def decodeP1(ps):
    u = decodeP(ps); return u if u is not None and accepts(u) else None
def zero_suffix_ok(d):
    i = next((k for k, b in enumerate(d) if b == 0), len(d)); return all(b == 0 for b in d[i:])
def classify(value, script):
    if value != 10000 or len(script) != 25 or script[:3] != [0x76, 0xa9, 20] or script[23:] != [0x88, 0xac]: return False
    p = script[3:23]
    return (len(p) == 20 and p[0] == 67 and p[1] == 70 and p[3] == 58 and (marker(p) == 65 or 49 <= marker(p) <= 52)
            and zero_suffix_ok(p[4:]))
p2pkh = lambda p: [0x76, 0xa9, 20] + p + [0x88, 0xac]

rng = random.Random(281128)
vec = []  # (label, payload list)
for n in (1, 7, 16, 17, 32, 33, 48, 49, 64):
    u = [rng.randint(0x20, 0x7e) for _ in range(n)]
    for perm in itertools.permutations(encode(u)): vec.append((f"genuine n={n}", list(perm)))
vec += [
  ("H5 empty registration (CFA: + 16 NUL)", [pad20([67, 70, 65, 58])]),
  ("H5 NUL-containing name", [pad20([67, 70, 65, 58, 97, 0, 98])]),
  ("H5 non-printable byte 0x7f", [pad20([67, 70, 65, 58, 0x7f])]),
  ("H5 natural-number byte 300", [pad20([67, 70, 65, 58, 300])]),
  ("H5 byte 256", [pad20([67, 70, 65, 58, 256])]),
  ("H6 lone CF2 output", [pad20([67, 70, 50, 58, 97, 98])]),
  ("H6 lone CF1 short output", [pad20([67, 70, 49, 58, 97])]),
  ("H6 CF1 short + CF2 (non-canonical split)", [pad20([67, 70, 49, 58, 97]), pad20([67, 70, 50, 58, 98])]),
  ("empty list", []),
]
src = "import RltDsc002b\nopen RltDsc.V1Perm RltDsc.DecodeP1 RltDsc.V5Burn\n"
src += "def vs : List (List (List Nat)) := [" + ",".join("[" + ",".join(map(str, ps)) + "]" for _, ps in vec) + "]\n"
src += 'def o (x : Option (List Nat)) : String := match x with | none => "none" | some u => toString u\n'
src += 'def cls (ps : List (List Nat)) : String := toString (ps.map fun p => classify ⟨10000, p2pkh p⟩)\n'
src += '#eval IO.println ("\\n".intercalate (vs.map fun ps => o (decodeP ps) ++ "|" ++ o (decodeStrict ps) ++ "|" ++ o (decodeP1 ps) ++ "|" ++ cls ps))\n'
with tempfile.NamedTemporaryFile("w", suffix=".lean", delete=False) as f: f.write(src); lf = f.name
out = subprocess.run(["lake", "env", "lean", lf], cwd=sys.argv[1], capture_output=True, text=True, check=True).stdout.strip().splitlines()
os.unlink(lf)
pyo = lambda x: "none" if x is None else "[" + ", ".join(map(str, x)) + "]"
pyb = lambda l: "[" + ", ".join("true" if b else "false" for b in l) + "]"
fails, rows = 0, {}
for (label, ps), lo in zip(vec, out):
    py = "|".join([pyo(decodeP(ps)), pyo(decodeStrict(ps)), pyo(decodeP1(ps)), pyb([classify(10000, p2pkh(p)) for p in ps])])
    if py != lo: fails += 1; print("MISMATCH", label, "lean:", lo, "python:", py)
    if not label.startswith("genuine"): rows[label] = lo
    elif decodeP1(ps) != decodeP(ps) or decodeP1(ps) is None: fails += 1; print("FAIL genuine not accepted", label)
print(f"vectors={len(vec)} lean_outputs={len(out)} genuine_permutations={sum(1 for l, _ in vec if l.startswith('genuine'))}")
print("columns: decodeP | decodeStrict(002a) | decodeP1(002b) | classify per output")
for k, v in rows.items(): print(f"  {k}: {v}")
expect = {"H5 empty registration (CFA: + 16 NUL)": ("[]", "[]", "none"),
          "H6 lone CF2 output": ("none", "none", "none")}
for k, (a, b, c) in expect.items():
    got = rows[k].split("|")[:3]
    if got != [a, b, c]: fails += 1; print("FAIL expectation", k, got)
if "true" not in rows["H6 lone CF2 output"].split("|")[3]: fails += 1; print("FAIL lone CF2 should be classified")
print(f"# fails={fails + (len(out) != len(vec))}")
sys.exit(1 if fails or len(out) != len(vec) else 0)
