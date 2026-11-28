#!/usr/bin/env python3
"""P4 differential: real GetProofOfStakeReward, baseline build vs proposals build.
Usage: subsidy_diff.py <baseline_bin> <proposal_bin>"""
import importlib.util, os, random, subprocess, sys, tempfile
here = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("pos", os.path.join(here, "..", "..", "..", "rlt-dsc-001", "harness", "pos_checks.py"))
pos = importlib.util.module_from_spec(spec); spec.loader.exec_module(pos)
INT64_MAX = 2**63 - 1
rng = random.Random(281126)
bits = sorted({(rng.randint(28, 31) << 24) | rng.randint(1, 0x7fffff) for _ in range(150)} | {0x1e00ffff, 0x1d00ffff, 0x1c00ffff})
cases = []
for era in ("pre", "post"):
    for b in bits:
        r = pos.reward_rate(pos.set_compact(b), era == "post")[0]
        thr = INT64_MAX // (r * 33)
        ages = {0, 1, 12053, 365243, thr - 1, thr, thr + 1, thr + 10**6, 2**62}
        ages |= {rng.randint(0, thr) for _ in range(20)}
        for a in sorted(ages):
            cases.append((era, b, a, r, thr))
inp = "".join(f"{e} {b:08x} {a}\n" for e, b, a, _, _ in cases)
def run(binary):
    with tempfile.TemporaryDirectory() as home:
        out = subprocess.run([binary], input=inp, capture_output=True, text=True, check=True, env={**os.environ, "HOME": home}).stdout
    return [int(l.split()[3]) for l in out.splitlines()]
base, prop = run(sys.argv[1]), run(sys.argv[2])
fails = inside = outside = 0
for (e, b, a, r, thr), vb, vp in zip(cases, base, prop):
    exact = r * a * 33 // 12053
    if a <= thr:
        inside += 1
        if not (vb == vp == exact): fails += 1; print("FAIL inside", e, hex(b), a, vb, vp, exact)
    else:
        outside += 1
        if vp != 0: fails += 1; print("FAIL outside", e, hex(b), a, vp)
print(f"cases={len(cases)} inside_safe_region={inside} (baseline == proposal == exact floor) outside={outside} (proposal == 0; baseline is undefined behaviour)")
print(f"# fails={fails}")
sys.exit(1 if fails else 0)
