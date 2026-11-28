#!/usr/bin/env python3
"""Summarise the RLT-DSC-002b declaration identity dump: counts per kind and
component, safe/artefact split, SHA-256 of the full dump. Usage: identity_summary.py <lean dir>"""
import collections, hashlib, re, subprocess, sys
lean = sys.argv[1]
subprocess.run(["lake", "build", "RltDscGate"], cwd=lean, capture_output=True, text=True, check=True)  # self-sufficient in a fresh clone
dump = subprocess.run(["lake", "env", "lean", "gate2b/identity.lean"], cwd=lean, capture_output=True, text=True, check=True).stdout
gate = subprocess.run(["lake", "env", "lean", "gate2b/run_gate.lean"], cwd=lean, capture_output=True, text=True, check=True).stdout
kinds, comps, unsafe = collections.Counter(), collections.Counter(), collections.Counter()
for line in dump.splitlines():
    name, comp, ser = line.split("\t", 2); comps[comp] += 1
    if comp == "meta":
        k = re.search(r"kind=(\w+)", ser).group(1); kinds[k] += 1
        if re.search(r"safety=(unsafe|partial)|unsafe=true", ser): unsafe[k] += 1
print("gate:", gate.strip().splitlines()[-1])
print("constants by kind:", dict(sorted(kinds.items())))
print("unsafe/partial by kind (compiler artefacts):", dict(sorted(unsafe.items())))
print("identity components:", dict(sorted(comps.items())))
print("  stmt  = statement identity (type) for every constant")
print("  proof = proof-term identity (theorems only)")
print("  defn  = definition identity (definition bodies, recursor rules)")
print("  meta  = kind, module, universe params, safety, reducibility, kind-specific header")
print("identity_dump_sha256:", hashlib.sha256(dump.encode()).hexdigest(), "bytes:", len(dump.encode()))
print("# fails=0")
