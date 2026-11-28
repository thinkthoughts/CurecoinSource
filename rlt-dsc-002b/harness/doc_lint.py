#!/usr/bin/env python3
"""RLT-DSC-002b documentation lint for H3/H4/H6 wording (and H2 identity wording).
Usage: doc_lint.py <report.md>"""
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
body = "\n".join(l for l in text.splitlines() if not l.lstrip().startswith(">"))  # quoted lines exempt
rules = [
 ("H3 EC1/EC2 classified as sufficient", lambda t: "EC1 and EC2 are sufficient safety conditions" in t),
 ("H3 non-necessity stated", lambda t: "EC1_not_necessary" in t),
 ("H3 no necessity claim", lambda t: not re.search(r"necessary and sufficient|necessary condition", t, re.I)),
 ("H3 no unconditional reachability", lambda t: not re.search(r"\b(is|are|currently) unreachable\b|cannot reach", t, re.I)),
 ("H3 four notions separated", lambda t: all(s in t for s in ("abstract_constraints_not_imply_EC1", "witness_overflows_at_cap", "Consensus validity", "Historical reachability"))),
 ("H4 attainment scoped to the abstract model", lambda t: "attainment within the abstract per-height reward model" in t),
 ("H4 no consensus-valid attaining history claimed", lambda t: "No existence proof of a consensus-valid attaining history" in t),
 ("H2 proof-term identity distinguished", lambda t: all(s in t for s in ("**statement identity**", "**proof-term identity**", "**definition identity**"))),
 ("H2 old text manifest described without proof terms", lambda t: "recorded **no** proof-term identity" in t),
 ("H6 notions separated", lambda t: all(s in t for s in ("Genuine registration", "Classifier membership", "Spendability", "Observed spending"))),
 ("H6 what a spend falsifies", lambda t: "falsifies Assumption A" in t and "does not decide whether the output was genuine" in t),
 ("status: independent acceptance pending", lambda t: "independent acceptance pending" in t.lower()),
]
fails = 0
for name, f in rules:
    ok = f(body); fails += not ok; print(f"{'ok  ' if ok else 'FAIL'} {name}")
print(f"# fails={fails}"); sys.exit(1 if fails else 0)
