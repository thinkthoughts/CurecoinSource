#!/usr/bin/env python3
"""RLT-DSC-002c K6 — adversarial controls against a verified positive baseline.

Reuses the RLT-DSC-002b mutation set unchanged (definitions executed from
rlt-dsc-002b/harness/controls_2b.py, whose own driver loop is not run), and:
  1. runs the positive control first; unless the RLT-DSC-002b gate PASSes on the
     unmutated copy, no control is evaluated and the run exits 3
     ("baseline unverified": an environment problem, never a detection result);
  2. accepts a negative control only if its exit status AND its exact failing-
     stage set equal registry/control_expectations_2b.json AND the expected
     detection text appears (2b's own criterion). A different stage set is
     reported as "unrelated failure", a passing gate as "missed detection";
  3. writes outputs only to --out: the legacy-format records
     rlt-dsc-002b/results/{reproductions,negative_controls_2b}.txt and
     rlt-dsc-002c/results/controls_2c.txt.
Usage: controls_2c.py --out OUT"""
import argparse, ast, json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
SRC = os.path.join(REPO, "rlt-dsc-002b", "harness", "controls_2b.py")

def load_2b():
    src = open(SRC).read(); cut = src.index("repro, ctrl, fails = [], [], 0")
    ns = {"__file__": SRC, "__name__": "controls_2b_defs"}
    exec(compile(src[:cut], SRC, "exec"), ns)
    return ns

def stages_of(new_txt):
    m = re.search(r"failed_stages=(\[.*?\])", new_txt); return ast.literal_eval(m.group(1)) if m else None

def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True); tmp = path + ".tmp"
    open(tmp, "w").write(text); os.replace(tmp, path)

def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--out", required=True); a = ap.parse_args()
    ns = load_2b(); M, one = ns["M"], ns["one"]
    exp = json.load(open(os.path.join(HERE, "..", "registry", "control_expectations_2b.json")))["controls"]
    names = [m[0] for m in M]
    if sorted(names) != sorted(exp): print("FAIL control set differs from registered expectations"); sys.exit(1)
    report = []
    p0 = M[0]; assert p0[0].startswith("P0")
    ok, old_txt, new_txt = one(*p0)
    if not (ok and stages_of(new_txt) == []):
        report.append(f"BASELINE UNVERIFIED: {p0[0]}: RLT-DSC-002b gate {new_txt}")
        report.append("no negative control evaluated (environment problem, not a detection result)")
        write(os.path.join(a.out, "rlt-dsc-002c/results/controls_2c.txt"), "\n".join(report) + "\n# status=unsupported\n")
        print("\n".join(report)); sys.exit(3)
    repro, ctrl = [f"{p0[0]}: RLT-DSC-002a gate {old_txt}"], [f"ok   {p0[0]}: RLT-DSC-002b gate {new_txt} expected={p0[2]!r}"]
    report.append(f"baseline verified: {p0[0]} PASS")
    fails = 0; counts = {"intended": 0, "missed": 0, "unrelated": 0}
    for name, mut, expect in M[1:]:
        ok, old_txt, new_txt = one(name, mut, expect)
        st = stages_of(new_txt); e = exp[name]
        exit_ok = f"exit={e['exit']}" in new_txt
        if ok and exit_ok and st == e["failed_stages"]: verdict = "intended"
        elif st == []: verdict = "missed"
        else: verdict = "unrelated"
        counts[verdict] += 1; fails += verdict != "intended"
        repro.append(f"{name}: RLT-DSC-002a gate {old_txt}")
        ctrl.append(f"{'ok  ' if ok else 'BAD '} {name}: RLT-DSC-002b gate {new_txt} expected={expect!r}")
        report.append(f"{verdict:9s} {name}: stages={st} registered={e['failed_stages']}")
    legacy_fails = sum(1 for l in ctrl if l.startswith("BAD "))
    write(os.path.join(a.out, "rlt-dsc-002b/results/reproductions.txt"), "\n".join(repro) + "\n")
    write(os.path.join(a.out, "rlt-dsc-002b/results/negative_controls_2b.txt"), "\n".join(ctrl) + f"\ncontrols={len(M)} # fails={legacy_fails}\n")
    report.append(f"controls={len(M)} baseline=verified intended={counts['intended']} missed={counts['missed']} unrelated={counts['unrelated']}")
    report.append(f"# fails={fails}")
    write(os.path.join(a.out, "rlt-dsc-002c/results/controls_2c.txt"), "\n".join(report) + "\n")
    print("\n".join(report[-2:])); sys.exit(1 if fails else 0)

if __name__ == "__main__":
    main()
