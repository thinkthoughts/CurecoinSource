#!/usr/bin/env python3
"""RLT-DSC-002a verification gate (fail closed).

Stages (every one must pass; any exception or mismatch is a failure):
  I  source identity   baseline commit/tree present; lean-toolchain pinned
  B  Lean build        `lake build` of RltDsc, RltDsc002a, RltDscSpec
  L  Lean gate         G1-G8 (RltDscSpec.gateMain), exact acceptance line
  D  declaration text  SHA-256 of every declaration's printed type/value = manifest
  T  token scan        forbidden constructs absent from library sources
  E  evidence          SHA-256 of evidence files = manifest; every 'fails=' count is 0
Usage: gate.py [--repo R] [--lean-dir D] [--evidence-root E] [--record]
"""
import argparse, hashlib, json, os, re, subprocess, sys

def sh(cmd, cwd, check=True):
    p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)
    if check and p.returncode != 0:
        raise RuntimeError(f"{' '.join(cmd)} exited {p.returncode}: {(p.stdout + p.stderr)[-2000:]}")
    return p

def sha(path): return hashlib.sha256(open(path, "rb").read()).hexdigest()

def main():
    here = os.path.dirname(os.path.abspath(__file__))
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", default=os.path.abspath(os.path.join(here, "..", "..")))
    ap.add_argument("--lean-dir", default=None)
    ap.add_argument("--evidence-root", default=None)
    ap.add_argument("--record", action="store_true", help="rewrite manifests (self-review only)")
    a = ap.parse_args()
    repo = a.repo; lean = a.lean_dir or os.path.join(repo, "rlt-dsc-002", "lean")
    evroot = a.evidence_root or repo
    acc = json.load(open(os.path.join(here, "acceptance.json")))
    record = {"stages": {}, "result": "FAIL"}
    def stage(name, fn):
        try:
            record["stages"][name] = {"ok": True, "detail": fn()}
        except Exception as ex:  # fail closed
            record["stages"][name] = {"ok": False, "detail": str(ex)[-3000:]}
    def s_identity():
        t = sh(["git", "rev-parse", acc["baseline_commit"] + "^{tree}"], repo).stdout.strip()
        if t != acc["baseline_tree"]: raise RuntimeError(f"baseline tree {t}")
        sh(["git", "cat-file", "-e", acc["research_parent"] + "^{commit}"], repo)
        tc = open(os.path.join(lean, "lean-toolchain")).read().strip()
        if tc != acc["lean_toolchain"]: raise RuntimeError(f"toolchain {tc}")
        return {"baseline_tree": t, "toolchain": tc}
    def s_build():
        p = sh(["lake", "build", "RltDsc", "RltDsc002a", "RltDscSpec"], lean)
        return p.stdout.strip().splitlines()[-1]
    def s_gate():
        p = sh(["lake", "env", "lean", "gate/run_gate.lean"], lean, check=False)
        out = (p.stdout + p.stderr).strip()
        fails = [l for l in out.splitlines() if l.startswith("FAIL")]
        if p.returncode != 0 or out.splitlines()[-1:] != [acc["gate_line"]]:
            raise RuntimeError("\n".join(fails[:40]) or out[-1500:])
        return acc["gate_line"]
    def s_decl():
        out = sh(["lake", "env", "lean", "gate/dump.lean"], lean).stdout
        lines = [l for l in out.splitlines() if l.strip()]
        got = {l.split("\t", 1)[0]: hashlib.sha256(l.encode()).hexdigest() for l in lines}
        mpath = os.path.join(here, "decl_sha256.json")
        if a.record: json.dump(got, open(mpath, "w"), indent=1, sort_keys=True)
        exp = json.load(open(mpath))
        if len(lines) != acc["declaration_count"]: raise RuntimeError(f"declaration count {len(lines)}")
        diff = sorted(set(exp) ^ set(got)) + sorted(k for k in exp if k in got and exp[k] != got[k])
        if diff: raise RuntimeError("declaration text mismatch: " + ", ".join(diff[:20]))
        return {"declarations": len(got)}
    def s_tokens():
        hits = []
        for d in acc["lean_source_dirs"]:
            base = os.path.join(lean, "..", "..", d) if a.lean_dir else os.path.join(repo, d)
            base = os.path.join(lean, os.path.basename(d)) if a.lean_dir else base
            for fn in sorted(os.listdir(base)):
                for i, line in enumerate(open(os.path.join(base, fn)), 1):
                    code = re.sub(r"--.*$", "", line)
                    if any(re.search(r"\b" + re.escape(t) + r"\b", code) for t in acc["forbidden_tokens"]) or \
                       any(code.lstrip().startswith(s) for s in acc["forbidden_line_starts"]):
                        hits.append(f"{d}/{fn}:{i}: {line.strip()}")
        if hits: raise RuntimeError("forbidden constructs:\n" + "\n".join(hits))
        return "none"
    def s_evidence():
        mpath = os.path.join(here, "evidence_manifest.json")
        if a.record:
            import glob
            files = sorted({os.path.relpath(f, evroot) for g in acc["evidence_globs"] for f in glob.glob(os.path.join(evroot, g))}
                           - set(acc["evidence_exclude"]))
            json.dump({f: sha(os.path.join(evroot, f)) for f in files}, open(mpath, "w"), indent=1, sort_keys=True)
        exp = json.load(open(mpath))
        bad = []
        for rel, h in sorted(exp.items()):
            p = os.path.join(evroot, rel)
            if not os.path.exists(p): bad.append(f"missing {rel}"); continue
            if sha(p) != h: bad.append(f"sha256 {rel}")
            for m in re.finditer(r"fails=(\d+)", open(p, errors="replace").read()):
                if m.group(1) != "0": bad.append(f"{rel}: fails={m.group(1)}")
        if bad: raise RuntimeError("; ".join(bad))
        return {"files": len(exp)}
    for n, f in (("I_identity", s_identity), ("B_build", s_build), ("L_lean_gate", s_gate),
                 ("D_declaration_text", s_decl), ("T_token_scan", s_tokens), ("E_evidence", s_evidence)):
        stage(n, f)
    record["result"] = "PASS" if all(s["ok"] for s in record["stages"].values()) else "FAIL"
    print(json.dumps(record, indent=1))
    sys.exit(0 if record["result"] == "PASS" else 1)

if __name__ == "__main__":
    main()
