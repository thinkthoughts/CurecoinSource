#!/usr/bin/env python3
"""RLT-DSC-002b verification gate (fail closed). Supersedes rlt-dsc-002a/gate/gate.py,
which stays unchanged for evidence reproduction.

Stages (all must pass; any exception is a failure):
  I identity   baseline commit/tree, parent commit, toolchain, pinned SHA-256 of
               evidence_inventory.txt and decl_identity.json (in acceptance.json)
  B build      lake build RltDsc RltDsc002a RltDsc002b RltDscGate
  L Lean gate  RltDscGate.gateMain over EVERY library constant; exact acceptance
               line; module list equals the registered module list
  D identity   per-constant meta/stmt/proof/defn SHA-256 equal decl_identity.json;
               exact name and component sets; registered per-component counts
  T tokens     forbidden tokens in library sources, block and line comments removed
  E evidence   H1 strict checks (see check_evidence); summary lines '# fails=N' must be 0
"""
import argparse, hashlib, json, os, re, stat, subprocess, sys

HEX64 = re.compile(r"^[0-9a-f]{64}$")
SAFE_PATH = re.compile(r"^[A-Za-z0-9._/-]+$")

def sh(cmd, cwd, check=True):
    p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)
    if check and p.returncode != 0:
        raise RuntimeError(f"{' '.join(cmd)} exited {p.returncode}: {(p.stdout + p.stderr)[-2000:]}")
    return p

def sha_bytes(b): return hashlib.sha256(b).hexdigest()
def sha_file(p): return sha_bytes(open(p, "rb").read())

def no_dup_object(pairs):
    keys = [k for k, _ in pairs]
    dups = sorted({k for k in keys if keys.count(k) > 1})
    if dups: raise ValueError("duplicate JSON keys: " + ", ".join(dups))
    return dict(pairs)

def read_inventory(path):
    lines = [l.rstrip("\n") for l in open(path, encoding="utf-8")]
    items = [l for l in lines if l and not l.startswith("#")]
    if not items: raise ValueError("inventory is empty")
    if len(set(items)) != len(items): raise ValueError("inventory has duplicate paths")
    if items != sorted(items): raise ValueError("inventory is not sorted")
    return items

def validate_path(root, rel):
    """Relative, normalized, safe charset, no '..', no symlink anywhere, regular file inside root."""
    if not isinstance(rel, str) or not rel: raise ValueError(f"invalid path {rel!r}")
    if rel.startswith("/") or "\\" in rel or not SAFE_PATH.match(rel): raise ValueError(f"invalid path {rel!r}")
    parts = rel.split("/")
    if any(p in ("", ".", "..") for p in parts) or os.path.normpath(rel) != rel: raise ValueError(f"non-normalized path {rel!r}")
    cur = root
    for part in parts:
        cur = os.path.join(cur, part)
        st = os.lstat(cur)  # raises if missing
        if stat.S_ISLNK(st.st_mode): raise ValueError(f"symlink in path {rel!r}")
    if not stat.S_ISREG(os.lstat(cur).st_mode): raise ValueError(f"not a regular file {rel!r}")
    real_root = os.path.realpath(root)
    if os.path.commonpath([real_root, os.path.realpath(cur)]) != real_root: raise ValueError(f"path escapes root {rel!r}")
    return cur

def check_evidence(gate_dir, evroot, acc):
    inv_path = os.path.join(gate_dir, "evidence_inventory.txt")
    if sha_file(inv_path) != acc["evidence_inventory_sha256"]: raise ValueError("evidence_inventory.txt differs from pinned SHA-256")
    inventory = read_inventory(inv_path)
    if len(inventory) != acc["evidence_inventory_count"]: raise ValueError("inventory count differs from acceptance")
    raw = open(os.path.join(gate_dir, "evidence_manifest.json"), encoding="utf-8").read()
    man = json.loads(raw, object_pairs_hook=no_dup_object)
    if not isinstance(man, dict) or not man: raise ValueError("manifest is empty or not an object")
    missing = sorted(set(inventory) - set(man)); extra = sorted(set(man) - set(inventory))
    if missing: raise ValueError("manifest incomplete, missing: " + ", ".join(missing))
    if extra: raise ValueError("manifest expanded, unregistered: " + ", ".join(extra))
    bad = []
    for rel in inventory:
        h = man[rel]
        if not isinstance(h, str) or not HEX64.match(h): bad.append(f"malformed hash for {rel}"); continue
        p = validate_path(evroot, rel)
        if sha_file(p) != h: bad.append(f"sha256 mismatch {rel}")
        for m in re.finditer(r"(?m)(?<![\w'\"])fails=(\d+)\s*$", open(p, errors="replace").read()):
            if m.group(1) != "0": bad.append(f"{rel}: fails={m.group(1)}")
    if bad: raise ValueError("; ".join(bad))
    return {"files": len(inventory)}

def strip_comments(src):
    out, i, depth, n = [], 0, 0, len(src)
    while i < n:
        if src.startswith("/-", i): depth += 1; i += 2; continue
        if depth and src.startswith("-/", i): depth -= 1; i += 2; continue
        if depth: i += 1; continue
        if src.startswith("--", i):
            j = src.find("\n", i); i = n if j < 0 else j; continue
        if src[i] == '"':  # skip string literals
            j = i + 1
            while j < n and src[j] != '"': j += 2 if src[j] == "\\" else 1
            out.append(" "); i = j + 1; continue
        out.append(src[i]); i += 1
    return "".join(out)

def main():
    here = os.path.dirname(os.path.abspath(__file__))
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", default=os.path.abspath(os.path.join(here, "..", "..")))
    ap.add_argument("--lean-dir", default=None)
    ap.add_argument("--evidence-root", default=None)
    ap.add_argument("--record", action="store_true", help="rewrite decl_identity.json and evidence_manifest.json (self-review only)")
    a = ap.parse_args()
    repo = a.repo; lean = a.lean_dir or os.path.join(repo, "rlt-dsc-002", "lean"); ev = a.evidence_root or repo
    acc = json.load(open(os.path.join(here, "acceptance.json")), object_pairs_hook=no_dup_object)
    rec = {"stages": {}, "result": "FAIL"}
    def stage(name, fn):
        try: rec["stages"][name] = {"ok": True, "detail": fn()}
        except Exception as ex: rec["stages"][name] = {"ok": False, "detail": f"{type(ex).__name__}: {ex}"[-3000:]}
    def s_identity():
        t = sh(["git", "rev-parse", acc["baseline_commit"] + "^{tree}"], repo).stdout.strip()
        if t != acc["baseline_tree"]: raise ValueError(f"baseline tree {t}")
        sh(["git", "cat-file", "-e", acc["parent_commit"] + "^{commit}"], repo)
        tc = open(os.path.join(lean, "lean-toolchain")).read().strip()
        if tc != acc["lean_toolchain"]: raise ValueError(f"toolchain {tc}")
        if not a.record and sha_file(os.path.join(here, "decl_identity.json")) != acc["decl_identity_sha256"]:
            raise ValueError("decl_identity.json differs from pinned SHA-256")
        return {"baseline_tree": t, "toolchain": tc}
    def s_build():
        return sh(["lake", "build", "RltDsc", "RltDsc002a", "RltDsc002b", "RltDscGate"], lean).stdout.strip().splitlines()[-1]
    def s_gate():
        p = sh(["lake", "env", "lean", "gate2b/run_gate.lean"], lean, check=False)
        lines = (p.stdout + p.stderr).strip().splitlines()
        fails = [l for l in lines if l.startswith("FAIL")]
        mods = [l for l in lines if l.startswith("MODULES ")]
        if p.returncode != 0 or lines[-1:] != [acc["gate_line"]]: raise ValueError("\n".join(fails[:60]) or "\n".join(lines[-20:]))
        if mods != ["MODULES " + " ".join(acc["library_modules"])]: raise ValueError("library module set differs: " + (mods[0] if mods else "none"))
        return acc["gate_line"]
    def s_decl():
        out = sh(["lake", "env", "lean", "gate2b/identity.lean"], lean).stdout
        got, seen = {}, set()
        for line in out.splitlines():
            if not line: continue
            name, comp, ser = line.split("\t", 2)
            if (name, comp) in seen: raise ValueError(f"duplicate identity record {name} {comp}")
            seen.add((name, comp)); got.setdefault(name, {})[comp] = sha_bytes(ser.encode())
        path = os.path.join(here, "decl_identity.json")
        if a.record: json.dump(got, open(path, "w"), indent=0, sort_keys=True)
        exp = json.load(open(path), object_pairs_hook=no_dup_object)
        counts = {c: sum(1 for v in got.values() if c in v) for c in ("meta", "stmt", "proof", "defn")}
        if counts != acc["identity_counts"]: raise ValueError(f"identity counts {counts}")
        diff = sorted(set(exp) ^ set(got))
        diff += sorted(f"{n}:{c}" for n in set(exp) & set(got) for c in set(exp[n]) | set(got[n]) if exp[n].get(c) != got[n].get(c))
        if diff: raise ValueError("identity mismatch: " + ", ".join(diff[:30]))
        return counts
    def s_tokens():
        hits = []
        for d in acc["library_source_dirs"]:
            base = os.path.join(lean, d)
            for fn in sorted(os.listdir(base)) + []:
                code = strip_comments(open(os.path.join(base, fn), encoding="utf-8").read())
                for t in acc["forbidden_tokens"]:
                    if re.search(r"(?<![A-Za-z0-9_.])" + re.escape(t) + r"(?![A-Za-z0-9_])", code): hits.append(f"{d}/{fn}: {t}")
        for f in acc["library_root_files"]:
            code = strip_comments(open(os.path.join(lean, f), encoding="utf-8").read())
            for t in acc["forbidden_tokens"]:
                if re.search(r"(?<![A-Za-z0-9_.])" + re.escape(t) + r"(?![A-Za-z0-9_])", code): hits.append(f"{f}: {t}")
        if hits: raise ValueError("forbidden tokens: " + "; ".join(hits))
        return "none"
    def s_evidence():
        if a.record:
            inv = read_inventory(os.path.join(here, "evidence_inventory.txt"))
            json.dump({r: sha_file(validate_path(ev, r)) for r in inv}, open(os.path.join(here, "evidence_manifest.json"), "w"), indent=1, sort_keys=True)
        return check_evidence(here, ev, acc)
    for n, f in (("I_identity", s_identity), ("B_build", s_build), ("L_lean_gate", s_gate),
                 ("D_declaration_identity", s_decl), ("T_token_scan", s_tokens), ("E_evidence", s_evidence)):
        stage(n, f)
    rec["result"] = "PASS" if all(s["ok"] for s in rec["stages"].values()) else "FAIL"
    print(json.dumps(rec, indent=1))
    sys.exit(0 if rec["result"] == "PASS" else 1)

if __name__ == "__main__":
    main()
