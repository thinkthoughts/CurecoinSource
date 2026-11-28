#!/usr/bin/env python3
"""F1 cross-check: Lean `RltDsc.V1Perm.decodeP` (evaluated by Lean) versus an
independent Python reference decoder, on all output permutations of genuine
encodings and on adversarial payload lists. Usage: f1_decoder_crosscheck.py <lean dir>"""
import itertools, os, random, subprocess, sys, tempfile

def pad20(b): return b + [0] * (20 - len(b))
def encode(u):
    if len(u) > 64: return None
    if len(u) <= 16: return [pad20([67, 70, 65, 58] + u)]
    k = (len(u) + 15) // 16
    return [pad20([67, 70, 49 + i, 58] + u[16 * i:16 * i + 16]) for i in range(k)]
def strip(d):
    while d and d[-1] == 0: d = d[:-1]
    return d
def decode_ref(ps):
    """Independent reference: unique marker per index, then fail-closed re-encode check."""
    marker = lambda p: p[2] if len(p) > 2 else 0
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

rng = random.Random(28112026)
vectors = []   # (payload list, expected)
names = [[rng.randint(0x20, 0x7e) for _ in range(n)] for n in (1, 5, 16, 17, 31, 32, 33, 48, 49, 63, 64)]
for u in names:
    e = encode(u)
    for perm in itertools.permutations(e):
        vectors.append((list(perm), u))
u64 = names[-1]; e64 = encode(u64); u33 = names[6]; e33 = encode(u33)
adv = {
  "empty list": [],
  "lone CF1": [e33[0]],
  "duplicate chunk": [e33[0], e33[0], e33[2]],
  "missing chunk (two of three)": [e33[0], e33[2]],
  "extra output": e33 + [e33[1]],
  "marker A inside multi": [pad20([67, 70, 65, 58] + u33[:16])] + e33[1:],
  "unknown marker 5": [e33[0], e33[1], e33[2][:2] + [53] + e33[2][3:]],
  "index swapped between chunks": [e33[0][:2] + [50] + e33[0][3:], e33[1][:2] + [49] + e33[1][3:], e33[2]],
  "non-zero byte after padding": [e33[0], e33[1], e33[2][:19] + [65]],
  "wrong length 21": [e33[0], e33[1], e33[2] + [0]],
  "corrupted prefix": [[68] + e33[0][1:], e33[1], e33[2]],
  "short first chunk (non-canonical split)": [pad20([67, 70, 49, 58] + u33[:15]), pad20([67, 70, 50, 58] + u33[15:31]), pad20([67, 70, 51, 58] + u33[31:])],
  "five outputs": e64 + [e33[0]],
}
# Two adversarial lists ARE genuine baseline encodings of other names:
swapped_name = u33[16:32] + u33[:16] + u33[32:]
nul_name = u33[:32] + [u33[32]] + [0] * 14 + [65]
accepted_adv = {"index swapped between chunks": swapped_name, "non-zero byte after padding": nul_name}
for k, ps in adv.items(): vectors.append((ps, accepted_adv.get(k)))
def printable(u): return all(0x20 <= b <= 0x7e for b in u)
def decode_strict_ref(ps):
    u = decode_ref(ps); return u if u is not None and printable(u) else None

lean_src = "import RltDsc002a\nopen RltDsc.V1Perm\n"
lean_src += "def vs : List (List (List Nat)) := [" + ",".join("[" + ",".join(str(p) for p in ps) + "]" for ps, _ in vectors) + "]\n"
lean_src += '#eval IO.println ("\\n".intercalate (vs.map fun ps => (match decodeP ps with | none => "none" | some u => toString u) ++ "|" ++ (match decodeStrict ps with | none => "none" | some u => toString u)))\n'
with tempfile.NamedTemporaryFile("w", suffix=".lean", delete=False) as f: f.write(lean_src); lf = f.name
out = subprocess.run(["lake", "env", "lean", lf], cwd=sys.argv[1], capture_output=True, text=True, check=True).stdout.strip().splitlines()
os.unlink(lf)
fails = 0
parse = lambda t: None if t == "none" else [int(x) for x in t.strip("[]").split(",") if x.strip()]
for (ps, exp), lo in zip(vectors, out):
    lp, ls = map(parse, lo.split("|"))
    ref, refs = decode_ref(ps), decode_strict_ref(ps)
    exps = exp if exp is not None and printable(exp) else None
    if not (lp == ref == exp and ls == refs == exps): fails += 1; print("MISMATCH", ps, exp, ref, lp, refs, ls)
nperm = len(vectors) - len(adv)
print(f"genuine_permutation_vectors={nperm} (all orderings of 11 names, 1-4 outputs) adversarial_vectors={len(adv)}")
for k in adv:
    print(f"  {k}: " + ("decodeP accepts a different genuine encoding" + ("; decodeStrict rejects (non-printable name)" if not printable(accepted_adv[k]) else "; decodeStrict accepts") if k in accepted_adv else "rejected by decodeP and decodeStrict"))
print(f"lean_outputs={len(out)} vectors={len(vectors)}")
print(f"# fails={fails}")
sys.exit(1 if fails or len(out) != len(vectors) else 0)
