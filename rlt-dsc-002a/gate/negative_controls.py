#!/usr/bin/env python3
"""RLT-DSC-002a adversarial regression tests for the verification gate.

Each control copies the Lean project (and, where needed, the evidence files)
into its own temporary directory, applies one mutation, runs gate.py against
the copy and requires: exit status 1 AND the expected failure text. The
positive control requires PASS. A control that fails for an unexpected reason
counts as a test failure (so a build break cannot masquerade as detection)."""
import json, os, re, shutil, subprocess, sys, tempfile
here = os.path.dirname(os.path.abspath(__file__)); repo = os.path.abspath(os.path.join(here, "..", ".."))
lean = os.path.join(repo, "rlt-dsc-002", "lean")

def edit(path, old, new, count=1):
    s = open(path).read()
    if s.count(old) < 1: raise SystemExit(f"mutation anchor missing in {path}: {old[:60]}")
    open(path, "w").write(s.replace(old, new, count))
def append(path, text): open(path, "a").write(text)

M = [
 ("P0 positive control (unmodified)", None, "PASS"),
 ("N1 sorry in a headline proof", lambda d: edit(f"{d}/RltDsc/V3PosBisection.lean",
    "  have hm := bisect_mem_outcomes (pred 520000 Tlim T) 6 40000 520000\n  have ha := outcomes_post_range\n  rw [List.all_eq_true] at ha\n  have := ha _ hm\n  simp at this\n  exact this\n", "  sorry\n"),
    "depends on axiom sorryAx"),
 ("N2 user axiom used by a theorem", lambda d: append(f"{d}/RltDsc002a/V4Conditions.lean",
    "\naxiom cheat : False\ntheorem cheat_thm : 1 = 2 := cheat.elim\n"), "FAIL G7 cheat: axiom declared in library"),
 ("N3 native_decide", lambda d: edit(f"{d}/RltDsc/V3PosBisection.lean",
    "theorem exhausts_post : exhausts 6 40000 520000 = true := by decide",
    "theorem exhausts_post : exhausts 6 40000 520000 = true := by native_decide"), "Lean.ofReduceBool"),
 ("N4 weakened headline statement (stronger premise)", lambda d: edit(f"{d}/RltDsc/V2PowSchedule.lean",
    "theorem reward_tail (h : Nat) (hh : 23 * INTERVAL ≤ h)", "theorem reward_tail (h : Nat) (hh : 24 * INTERVAL ≤ h)"),
    "FAIL G3 RltDsc.V2.reward_tail"),
 ("N5 definition drift with proofs intact", lambda d: edit(f"{d}/RltDsc002a/V4Conditions.lean",
    "def GENESIS : Nat := 1398151422", "def GENESIS : Nat := 1398151423"),
    "FAIL G4 RltDsc.V4Conditions.GENESIS: definition fingerprint changed"),
 ("N6 missing declaration", lambda d: edit(f"{d}/RltDsc002a/V1Perm.lean",
    "/-- Empty input is rejected. -/\ntheorem reject_empty : decodeP [] = none := by decide", ""), "FAIL G1 missing declaration RltDsc.V1Perm.reject_empty"),
 ("N7 unregistered declaration with unexpected dependency", lambda d: (edit(f"{d}/RltDsc002a/V2Terms.lean",
    "import RltDsc.V2PowSchedule", "import RltDsc.V2PowSchedule\nimport Lean"),
    append(f"{d}/RltDsc002a/V2Terms.lean", "\ndef RltDsc.V2Terms.extraName : Lean.Json := Lean.Json.null\n")),
    "FAIL G6 RltDsc.V2Terms.extraName"),
 ("N8 implemented_by", lambda d: append(f"{d}/RltDsc002a/V2Terms.lean",
    "\ndef RltDsc.V2Terms.fastF (n : Nat) : Nat := n\n@[implemented_by RltDsc.V2Terms.fastF] def RltDsc.V2Terms.slowF (n : Nat) : Nat := n + 0\n"),
    "@[implemented_by]"),
 ("N9 registry fingerprint tampered", lambda d: (lambda p, s: open(p, "w").write(
    re.sub(r'(⟨`RltDsc\.V3\.ratePost_range, "thm", )(\d+)', lambda m: m.group(1) + str(int(m.group(2)) + 1), s)))(f"{d}/RltDscSpec/Registry.lean", open(f"{d}/RltDscSpec/Registry.lean").read()),
    "FAIL G4 RltDsc.V3.ratePost_range: type fingerprint changed"),
 ("N10 independent statement tampered", lambda d: edit(f"{d}/RltDscSpec/Statements.lean",
    "def ratePost_range : Prop := ∀ (Tlim T : Nat), 47500 ≤", "def ratePost_range : Prop := ∀ (Tlim T : Nat), 47000 ≤"),
    "FAIL G3 RltDsc.V3.ratePost_range"),
 ("N11 build break", lambda d: append(f"{d}/RltDsc002a/V5Burn.lean", "\ntheorem broken : 1 = 2 := rfl\n"), "B_build"),
 ("N12 evidence tampered", "EVIDENCE", "fails=1"),
]

def run(name, mut, expect):
    with tempfile.TemporaryDirectory() as t:
        d = os.path.join(t, "lean"); shutil.copytree(lean, d, symlinks=True)
        ev = repo
        if mut == "EVIDENCE":
            ev = os.path.join(t, "ev")
            for sub in ("rlt-dsc-001/results", "rlt-dsc-002/results", "rlt-dsc-002a/results"):
                shutil.copytree(os.path.join(repo, sub), os.path.join(ev, sub))
            edit(os.path.join(ev, "rlt-dsc-002/results/differential_pos.txt"), "# fails=0", "# fails=1")
        elif mut: mut(d)
        p = subprocess.run([sys.executable, "-I", os.path.join(here, "gate.py"), "--repo", repo, "--lean-dir", d, "--evidence-root", ev],
                           capture_output=True, text=True)
        rec = json.loads(p.stdout) if p.stdout.strip().startswith("{") else {"result": "NO-RECORD"}
        failed = [k for k, v in rec.get("stages", {}).items() if not v["ok"]]
        text = p.stdout + p.stderr
        if expect == "PASS": ok = p.returncode == 0 and rec["result"] == "PASS"
        else: ok = p.returncode == 1 and rec["result"] == "FAIL" and (expect in text or expect in failed)
        return ok, p.returncode, failed

fails = 0
for name, mut, expect in M:
    ok, rc, failed = run(name, mut, expect)
    fails += not ok
    print(f"{'ok  ' if ok else 'BAD '} {name}: exit={rc} failed_stages={failed} expected={expect!r}")
print(f"controls={len(M)} # fails={fails}")
sys.exit(1 if fails else 0)
