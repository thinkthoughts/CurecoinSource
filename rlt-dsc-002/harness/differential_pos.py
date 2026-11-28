#!/usr/bin/env python3
"""RLT-DSC-002 three-way differential check of the PoS rate:
  (1) real GetProofOfStakeReward linked from the baseline build,
  (2) the Lean model RltDsc.V3.bisect evaluated by Lean (#eval),
  (3) the RLT-DSC-001 Python model.
Usage: differential_pos.py <real_pos_reward binary> <lean project dir>"""
import os, random, subprocess, sys, tempfile, importlib.util
here = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("pos", os.path.join(here, "..", "..", "rlt-dsc-001", "harness", "pos_checks.py"))
pos = importlib.util.module_from_spec(spec); spec.loader.exec_module(pos)
binary, leandir = sys.argv[1], sys.argv[2]

rng = random.Random(20261128)
bits = set()
for size in range(1, 34):
    for mant in (0x000001, 0x0000ff, 0x00ffff, 0x008000, 0x7fffff, 0x123456):
        bits.add((size << 24) | mant)
while len(bits) < 3000:
    bits.add((rng.randint(1, 33) << 24) | rng.randint(1, 0x7fffff))
bits = sorted(bits)
cases = [(era, b) for era in ("pre", "post") for b in bits]

with tempfile.TemporaryDirectory() as home:
    out = subprocess.run([binary], input="".join(f"{e} {b:08x}\n" for e, b in cases),
                         capture_output=True, text=True, env={**os.environ, "HOME": home}, check=True).stdout
real = {}
for line in out.splitlines():
    if line.startswith("#"): continue
    e, b, r = line.split(); real[(e, int(b, 16))] = int(r)

TL = pos.TARGET_LIMIT
targets = [pos.set_compact(b) for b in bits]
lean_src = "import RltDsc\nopen RltDsc.V3\n"
lean_src += f"def tl : Nat := {TL}\n"
lean_src += "def ts : List Nat := [" + ",".join(map(str, targets)) + "]\n"
lean_src += "#eval IO.println (\",\".intercalate ((ts.map (fun t => bisect 6 (pred 520000 tl t) 40000 520000)).map toString))\n"
lean_src += "#eval IO.println (\",\".intercalate ((ts.map (fun t => bisect 4 (pred 130000 tl t) 10000 130000)).map toString))\n"
with tempfile.NamedTemporaryFile("w", suffix=".lean", delete=False) as f:
    f.write(lean_src); lf = f.name
lean_out = subprocess.run(["lake", "env", "lean", lf], cwd=leandir, capture_output=True, text=True, check=True).stdout
os.unlink(lf)
rows = [list(map(int, l.split(","))) for l in lean_out.strip().splitlines()]
lean = {}
for b, rp, rq in zip(bits, rows[0], rows[1]):
    lean[("post", b)] = rp; lean[("pre", b)] = rq

fails = 0
for e, b in cases:
    t = pos.set_compact(b)
    py = pos.reward_rate(t, e == "post")[0]
    if not (real[(e, b)] == lean[(e, b)] == py):
        fails += 1
        if fails < 10: print(f"MISMATCH {e} {b:08x} real={real[(e,b)]} lean={lean[(e,b)]} py={py}")
vals = sorted(set(real.values()))
print(f"cases={len(cases)} distinct_rates_observed={len(vals)} min={vals[0]} max={vals[-1]}")
print(f"target_limit_compact={pos.get_compact(TL):08x}")
for line in out.splitlines():
    if line.startswith("#"): print(line)
print(f"# fails={fails}")
sys.exit(1 if fails else 0)
