#!/usr/bin/env python3
"""RLT-DSC-002c K2 — invariant and environment evidence identities.

Two identities, kept apart:
  invariant_manifest.json  SHA-256 of the invariant projection of every invariant/mixed file
  execution_manifest.json  SHA-256 of every execution record, and of the environment-metadata
                           lines of every mixed file (the committed reference environment)
Both manifests are derived from the committed evidence and pinned in registry/pins.json.

Commands
  record                 (self-review) write both manifests and pins from committed files
  check                  committed files vs both manifests; registry covers every committed
                         result file; registry classes are well formed
  compare OUT PROFILE    regenerated files in OUT vs invariant manifest for every file whose
                         profile <= PROFILE; environment lines reported, never required to match
"""
import glob, hashlib, json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
REG = os.path.join(HERE, "..", "registry")
PROFILES = {"lean": 0, "core": 1, "full": 2}
RESULT_DIRS = ["rlt-dsc-001/results", "rlt-dsc-002/results", "rlt-dsc-002a/results", "rlt-dsc-002b/results"]

def sha(b): return hashlib.sha256(b).hexdigest()
def nodup(pairs):
    keys = [k for k, _ in pairs]
    if len(set(keys)) != len(keys): raise ValueError("duplicate JSON keys")
    return dict(pairs)
def load(name): return json.load(open(os.path.join(REG, name)), object_pairs_hook=nodup)

def split(data: bytes, prefixes):
    inv, env = [], []
    for line in data.split(b"\n"):
        (env if any(line.startswith(p.encode()) for p in prefixes) else inv).append(line)
    return b"\n".join(inv), b"\n".join(env)

def projections(path, spec):
    data = open(path, "rb").read()
    if spec["class"] == "invariant": return data, b""
    if spec["class"] == "mixed": return split(data, spec["env_line_prefixes"])
    raise ValueError(spec["class"])

def classes():
    reg = load("evidence_classes.json")["files"]
    for rel, spec in reg.items():
        c = spec.get("class")
        if c not in ("invariant", "mixed", "execution-record"): raise ValueError(f"{rel}: bad class {c}")
        if c != "execution-record" and spec.get("profile") not in PROFILES: raise ValueError(f"{rel}: bad profile")
        if c == "mixed" and not spec.get("env_line_prefixes"): raise ValueError(f"{rel}: mixed without env rules")
    return reg

def committed_results():
    return sorted(os.path.relpath(f, REPO) for d in RESULT_DIRS for f in glob.glob(os.path.join(REPO, d, "*")) if os.path.isfile(f))

def build_manifests(reg):
    inv, exe = {}, {}
    for rel, spec in sorted(reg.items()):
        p = os.path.join(REPO, rel)
        if spec["class"] == "execution-record": exe[rel] = sha(open(p, "rb").read()); continue
        i, e = projections(p, spec); inv[rel] = sha(i)
        if spec["class"] == "mixed": exe[rel + "#environment-lines"] = sha(e)
    return inv, exe

def main():
    cmd = sys.argv[1]; reg = classes()
    if cmd == "record":
        inv, exe = build_manifests(reg)
        for n, d in (("invariant_manifest.json", inv), ("execution_manifest.json", exe)):
            json.dump(d, open(os.path.join(REG, n), "w"), indent=1, sort_keys=True)
        pins = {n: sha(open(os.path.join(REG, n), "rb").read()) for n in ("evidence_classes.json", "invariant_manifest.json", "execution_manifest.json")}
        json.dump(pins, open(os.path.join(REG, "pins.json"), "w"), indent=1, sort_keys=True); print("recorded", pins); return
    pins = load("pins.json"); bad = []
    for n, h in pins.items():
        if sha(open(os.path.join(REG, n), "rb").read()) != h: bad.append(f"pin mismatch {n}")
    inv_m, exe_m = load("invariant_manifest.json"), load("execution_manifest.json")
    if cmd == "check":
        missing = sorted(set(committed_results()) - set(reg)); extra = sorted(set(reg) - set(committed_results()))
        if missing: bad.append("unclassified committed results: " + ", ".join(missing))
        if extra: bad.append("registered but absent: " + ", ".join(extra))
        if not bad:
            inv, exe = build_manifests(reg)
            bad += [f"invariant identity {k}" for k in sorted(set(inv) | set(inv_m)) if inv.get(k) != inv_m.get(k)]
            bad += [f"execution identity {k}" for k in sorted(set(exe) | set(exe_m)) if exe.get(k) != exe_m.get(k)]
        rep = {"files": len(reg), "invariant": len(inv_m), "execution_identities": len(exe_m), "failures": bad}
        print(json.dumps(rep, indent=1)); print(f"# fails={len(bad)}"); sys.exit(1 if bad else 0)
    if cmd == "compare":
        out, prof = sys.argv[2], sys.argv[3]; rep = {"profile": prof, "verified": [], "not_in_profile": [], "environment": {}, "failures": bad}
        for rel, spec in sorted(reg.items()):
            if spec["class"] == "execution-record": continue
            if PROFILES[spec["profile"]] > PROFILES[prof]: rep["not_in_profile"].append(rel); continue
            p = os.path.join(out, rel)
            if not os.path.isfile(p) or os.path.islink(p): bad.append(f"not regenerated {rel}"); continue
            i, e = projections(p, spec)
            if sha(i) != inv_m[rel]: bad.append(f"invariant mismatch {rel}"); continue
            rep["verified"].append(rel)
            if spec["class"] == "mixed":
                ref = open(os.path.join(REPO, rel), "rb").read()
                rep["environment"][rel] = {"regenerated": e.decode(errors="replace"), "reference": split(ref, spec["env_line_prefixes"])[1].decode(errors="replace"),
                                           "same_as_reference": sha(e) == exe_m[rel + "#environment-lines"]}
        print(json.dumps(rep, indent=1)); print(f"# fails={len(bad)}"); sys.exit(1 if bad else 0)
    sys.exit(2)

if __name__ == "__main__":
    main()
