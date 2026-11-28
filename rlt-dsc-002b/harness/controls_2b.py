#!/usr/bin/env python3
"""RLT-DSC-002b reproductions and negative controls.

For every mutation (each in its own temporary copy):
  * the RLT-DSC-002a gate (rlt-dsc-002a/gate/gate.py, unchanged) is run to
    reproduce the original finding -> written to results/reproductions.txt;
  * the RLT-DSC-002b gate (rlt-dsc-002b/gate/gate2b.py) must exit 1 with the
    expected failure text -> results/negative_controls_2b.txt.
The positive control must PASS under both gates. Usage: controls_2b.py"""
import json, os, re, shutil, subprocess, sys, tempfile
here = os.path.dirname(os.path.abspath(__file__)); repo = os.path.abspath(os.path.join(here, "..", ".."))
LEAN = os.path.join(repo, "rlt-dsc-002", "lean")
OLD = os.path.join(repo, "rlt-dsc-002a", "gate"); NEW = os.path.join(repo, "rlt-dsc-002b", "gate")
EVDIRS = ["rlt-dsc-001/results", "rlt-dsc-002/results", "rlt-dsc-002a/results", "rlt-dsc-002b/results"]
EXCLUDED = ["_hidden", "inj", "injEq", "sizeOf_spec", "noConfusionType", "below", "brecOn", "binductionOn", "ibelow",
            "induct", "mutual_induct", "eq_def", "casesOn", "recOn", "rec", "noConfusion", "ctorIdx", "eq_7", "match_7", "proof_7"]

def run_gate(script, lean, ev):
    p = subprocess.run([sys.executable, "-I", script, "--repo", repo, "--lean-dir", lean, "--evidence-root", ev],
                       capture_output=True, text=True)
    try: rec = json.loads(p.stdout)
    except Exception: rec = {"result": "NO-RECORD", "stages": {}}
    failed = [k for k, v in rec["stages"].items() if not v["ok"]]
    return p.returncode, rec["result"], failed, p.stdout + p.stderr

def append(path, text): open(path, "a").write(text)
def edit(path, old, new):
    s = open(path).read()
    if old not in s: raise SystemExit(f"anchor missing: {old[:50]}")
    open(path, "w").write(s.replace(old, new, 1))

def lean_mut(fn):
    def m(t, lean, ev, gates): fn(lean)
    return m

def manifest_mut(fn):
    """fn(manifest_text, first_key, ev, gate_dir) -> new text; applied to each gate's own manifest copy."""
    def m(t, lean, ev, gates):
        for g in gates.values():
            p = os.path.join(g, "evidence_manifest.json"); s = open(p).read()
            key = sorted(json.loads(s))[0]
            open(p, "w").write(fn(s, key, ev, g))
    return m

def j(d): return json.dumps(d, indent=1, sort_keys=True)
def drop_first(s, k, ev, g): d = json.loads(s); d.pop(k); return j(d)
def expand(s, k, ev, g):
    d = json.loads(s); x = "COPYING"; shutil.copy(os.path.join(repo, x), os.path.join(ev, x))
    d[x] = __import__("hashlib").sha256(open(os.path.join(ev, x), "rb").read()).hexdigest(); return j(d)
def duplicate(s, k, ev, g):
    d = json.loads(s); return s.replace("{", "{\n \"%s\": \"%s\"," % (k, "0" * 64), 1)
def dotdot(s, k, ev, g):
    d = json.loads(s); h = d.pop(k); a, b = k.rsplit("/", 1); d[f"{a}/../{a.split('/')[-1]}/{b}"] = h; return j(d)
def absolute(s, k, ev, g):
    d = json.loads(s); h = d.pop(k); outside = os.path.join(os.path.dirname(ev), "outside_copy")
    shutil.copy(os.path.join(ev, k), outside); d[outside] = h; return j(d)
def wronghash(s, k, ev, g): d = json.loads(s); d[k] = "f" * 64; return j(d)
def malformed(s, k, ev, g): d = json.loads(s); d[k] = d[k].upper(); return j(d)

def symlink_mut(t, lean, ev, gates):
    k = "rlt-dsc-001/results/emission.txt"; tgt = os.path.join(t, "emission_elsewhere.txt")
    shutil.copy(os.path.join(ev, k), tgt); os.remove(os.path.join(ev, k)); os.symlink(tgt, os.path.join(ev, k))

def inventory_mut(fn):
    def m(t, lean, ev, gates):
        p = os.path.join(gates["new"], "evidence_inventory.txt"); open(p, "w").write(fn(open(p).read()))
    return m

def hidden_axiom(pattern):
    def f(lean):
        append(f"{lean}/RltDsc002a/V5Burn.lean",
               f"\n/-- hidden -/ axiom RltDsc.V5Burn.zzA.{pattern} : False\n"
               f"theorem RltDsc.V5Burn.zzT.{pattern} : (1 : Nat) = 2 := RltDsc.V5Burn.zzA.{pattern}.elim\n")
    return f

def flag_marked(lean):
    edit(f"{lean}/RltDsc002a/V5Burn.lean", "import RltDsc002a.V1Perm", "import RltDsc002a.V1Perm\nimport Lean")
    append(f"{lean}/RltDsc002a/V5Burn.lean",
           "\n/-- flagged -/ axiom RltDsc.V5Burn.zzFlag : False\n"
           "theorem RltDsc.V5Burn.zzFlagT : (1 : Nat) = 2 := RltDsc.V5Burn.zzFlag.elim\n"
           "run_cmd Lean.Elab.Command.liftCoreM (Lean.modifyEnv fun env => Lean.markAuxRecursor env `RltDsc.V5Burn.zzFlag)\n"
           "run_cmd Lean.Elab.Command.liftCoreM (Lean.modifyEnv fun env => Lean.markAuxRecursor env `RltDsc.V5Burn.zzFlagT)\n")

def proof_change(lean):  # statement unchanged, proof term changed
    edit(f"{lean}/RltDsc/V2PowSchedule.lean", "theorem table_length : table.length = 24 := by decide",
         "theorem table_length : table.length = 24 := rfl")

M = [
 ("P0 positive control", None, "PASS"),
 *[(f"H1 manifest {n}", manifest_mut(f), e) for n, f, e in [
    ("empty", lambda s, k, ev, g: "{}", "manifest is empty"),
    ("incomplete (one entry removed)", drop_first, "manifest incomplete"),
    ("expanded (unregistered file added)", expand, "manifest expanded"),
    ("duplicated key (wrong hash first)", duplicate, "duplicate JSON keys"),
    ("invalid path with '..'", dotdot, "manifest incomplete"),
    ("absolute path outside root", absolute, "manifest incomplete"),
    ("incorrect hash", wronghash, "sha256 mismatch"),
    ("malformed hash (uppercase)", malformed, "malformed hash")]],
 ("H1 symlinked evidence file", symlink_mut, "symlink in path"),
 ("H1 inventory edited (line removed)", inventory_mut(lambda s: "\n".join(l for l in s.splitlines() if not l.endswith("emission.txt")) + "\n"), "evidence_inventory.txt differs from pinned SHA-256"),
 ("H1 inventory emptied", inventory_mut(lambda s: ""), "evidence_inventory.txt differs from pinned SHA-256"),
 *[(f"H2 excluded name pattern '{p}' (doc-comment axiom + False theorem)", lean_mut(hidden_axiom(p)), f"zzA.{p}") for p in EXCLUDED],
 ("H2 env-flag exclusion (markAuxRecursor via import Lean)", lean_mut(flag_marked), "FAIL G9"),
 ("H2 proof-term change with statement unchanged", lean_mut(proof_change), "RltDsc.V2.table_length:proof"),
 ("C sorry in headline proof", lean_mut(lambda l: edit(f"{l}/RltDsc/V3PosBisection.lean",
    "  have hm := bisect_mem_outcomes (pred 520000 Tlim T) 6 40000 520000\n  have ha := outcomes_post_range\n  rw [List.all_eq_true] at ha\n  have := ha _ hm\n  simp at this\n  exact this\n", "  sorry\n")), "sorryAx"),
 ("C native_decide", lean_mut(lambda l: edit(f"{l}/RltDsc/V3PosBisection.lean",
    "exhausts 6 40000 520000 = true := by decide", "exhausts 6 40000 520000 = true := by native_decide")), "ofReduceBool"),
 ("C weakened headline statement", lean_mut(lambda l: edit(f"{l}/RltDsc/V2PowSchedule.lean",
    "(hh : 23 * INTERVAL ≤ h)", "(hh : 24 * INTERVAL ≤ h)")), "FAIL G3 RltDsc.V2.reward_tail"),
 ("C definition drift (proofs intact)", lean_mut(lambda l: edit(f"{l}/RltDsc002a/V4Conditions.lean",
    "def GENESIS : Nat := 1398151422", "def GENESIS : Nat := 1398151423")), "RltDsc.V4Conditions.GENESIS:defn"),
 ("C deleted theorem", lean_mut(lambda l: edit(f"{l}/RltDsc002b/DecodeP1.lean",
    "theorem decodeP1_rejects_empty_registration : decodeP1 [pad20 prefixA] = none := by decide\n", "")), "decodeP1_rejects_empty_registration"),
 ("C authored unsafe def", lean_mut(lambda l: append(f"{l}/RltDsc002b/V4Interp.lean", "\nunsafe def RltDsc.V4Interp.zzU : Nat := 0\n")), "authored unsafe/partial"),
 ("C authored partial def", lean_mut(lambda l: append(f"{l}/RltDsc002b/V4Interp.lean", "\npartial def RltDsc.V4Interp.zzP (n : Nat) : Nat := zzP n\n")), "zzP"),
 ("C implemented_by", lean_mut(lambda l: append(f"{l}/RltDsc002b/V4Interp.lean",
    "\ndef RltDsc.V4Interp.zzF (n : Nat) : Nat := n\n@[implemented_by RltDsc.V4Interp.zzF] def RltDsc.V4Interp.zzS (n : Nat) : Nat := n + 0\n")), "@[implemented_by]"),
 ("C statement tampered", lean_mut(lambda l: edit(f"{l}/RltDscGate/Statements.lean",
    "def decodeP1_never_empty : Prop := ∀ (ps : List (List Nat)), DecodeP1.decodeP1 ps ≠ some []",
    "def decodeP1_never_empty : Prop := ∀ (ps : List (List Nat)), DecodeP1.decodeP1 ps ≠ some [0]")), "FAIL G3 RltDsc.DecodeP1.decodeP1_never_empty"),
 ("C identity registry tampered", lambda t, lean, ev, gates: (lambda p: open(p, "w").write(open(p).read().replace('"stmt": "', '"stmt": "0', 1)))(os.path.join(gates["new"], "decl_identity.json")), "decl_identity.json differs"),
 ("C build break", lean_mut(lambda l: append(f"{l}/RltDsc002b/V2Attain.lean", "\ntheorem zzBroken : 1 = 2 := rfl\n")), "B_build"),
 ("C evidence content tampered", lambda t, lean, ev, gates: edit(os.path.join(ev, "rlt-dsc-002/results/differential_pos.txt"), "# fails=0", "# fails=1"), "fails=1"),
]

def one(name, mut, expect):
    with tempfile.TemporaryDirectory() as t:
        lean = os.path.join(t, "lean"); shutil.copytree(LEAN, lean, symlinks=True)
        ev = os.path.join(t, "ev")
        for d in EVDIRS: shutil.copytree(os.path.join(repo, d), os.path.join(ev, d), symlinks=True)
        gates = {"old": os.path.join(t, "gate_old"), "new": os.path.join(t, "gate_new")}
        shutil.copytree(OLD, gates["old"]); shutil.copytree(NEW, gates["new"])
        if mut: mut(t, lean, ev, gates)
        orc, ores, ofail, otxt = run_gate(os.path.join(gates["old"], "gate.py"), lean, ev)
        nrc, nres, nfail, ntxt = run_gate(os.path.join(gates["new"], "gate2b.py"), lean, ev)
        lean_rejected = "B_build" in ofail and "B_build" in nfail and expect != "B_build"
        if expect == "PASS": ok = nrc == 0 and nres == "PASS"
        else: ok = nrc == 1 and nres == "FAIL" and (expect in ntxt or expect in nfail)
        if name.startswith("P0"):
            old_txt = f"{ores} (positive control)"
        elif name.startswith("H1 inventory"):
            old_txt = "n/a (RLT-DSC-002a has no independent inventory)"
        elif name.startswith("C "):
            old_txt = f"{ores} stages={ofail} (informational; general control, not a reproduction target)"
        elif ores == "PASS":
            old_txt = "PASS (finding reproduced: mutation undetected)"
        else:
            old_txt = f"FAIL stages={ofail} (detected by the RLT-DSC-002a gate)"
        if lean_rejected: old_txt = "Lean rejected the mutation (build failure): not reproducible in this form"
        detail = ""
        if name.startswith("H2 proof-term"):
            m = re.search(r"identity mismatch: ([^\"]*)", ntxt); detail = f" identity_diff=[{m.group(1) if m else ''}]"
            diffs = [x.strip() for x in m.group(1).split(",")] if m else []
            # statement and definition identities must be unchanged; only proof-term identities may differ
            if "RltDsc.V2.table_length:proof" not in diffs or any(not x.endswith(":proof") for x in diffs): ok = False
            if ores != "PASS": old_txt = f"FAIL stages={ofail} (spurious: hygiene-scoped binder name in RltDsc.V2.sumFrom's printed body; proof terms are absent from the RLT-DSC-002a manifest)"
        return ok, old_txt, f"exit={nrc} failed_stages={nfail}{detail}"

repro, ctrl, fails = [], [], 0
for name, mut, expect in M:
    ok, old_txt, new_txt = one(name, mut, expect)
    fails += not ok
    repro.append(f"{name}: RLT-DSC-002a gate {old_txt}")
    ctrl.append(f"{'ok  ' if ok else 'BAD '} {name}: RLT-DSC-002b gate {new_txt} expected={expect!r}")
open(os.path.join(here, "..", "results", "reproductions.txt"), "w").write("\n".join(repro) + "\n")
open(os.path.join(here, "..", "results", "negative_controls_2b.txt"), "w").write("\n".join(ctrl) + f"\ncontrols={len(M)} # fails={fails}\n")
print("\n".join(ctrl)); print(f"controls={len(M)} # fails={fails}")
sys.exit(1 if fails else 0)
