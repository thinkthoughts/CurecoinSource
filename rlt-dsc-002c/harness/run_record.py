#!/usr/bin/env python3
"""Write and print the RLT-DSC-002c run record (environment metadata kept separate
from results). Exit 0 all stages passed, 1 any failure, 3 unsupported environment."""
import hashlib, json, os, platform, subprocess, sys
W, commit, dbefore, dafter = sys.argv[1:5]
rows = [l.rstrip("\n").split("\t") for l in open(os.path.join(W, "stages.tsv")) if l.strip()]
st = {n: {"rc": int(rc), "seconds": int(s), "status": "PASS" if rc == "0" else ("UNSUPPORTED" if rc == "3" else "FAIL")} for n, rc, s in rows}
pf = json.load(open(os.path.join(W, "preflight.json"))) if os.path.exists(os.path.join(W, "preflight.json")) else {}
def v(c):
    try: return subprocess.run(c, capture_output=True, text=True).stdout.strip().splitlines()[0]
    except Exception: return "unavailable"
env = {"os": pf.get("os"), "kernel": platform.release(), "git": v(["git", "--version"]), "python": platform.python_version(),
       "gxx": v(["g++", "--version"]), "lean_selected": v(["lean", "--version"]), "operator_default_lean_before": dbefore,
       "operator_default_lean_after": dafter, "operator_default_unchanged": dbefore == dafter,
       "satisfied_profiles": pf.get("satisfied_profiles"), "missing_for_requested": pf.get("missing")}
expected = ["S0_preflight", "S1_toolchain", "S2_source_identity", "S3_evidence_registry", "S4_lean_build", "S5a_gate_002a",
            "S5b_gate_002b", "S6_regenerate", "S7_controls", "S8_compare", "S9_tests", "S10_pristine"]
if st.get("S0_preflight", {}).get("status") == "UNSUPPORTED": result = "UNSUPPORTED"
elif [n for n in expected if n in st] == expected and all(s["status"] == "PASS" for s in st.values()) and env["operator_default_unchanged"]: result = "PASS"
else: result = "FAIL"
compare = None
cl = os.path.join(W, "S8_compare.log")
if os.path.exists(cl):
    txt = open(cl).read(); j = txt[:txt.rfind("# fails=")]
    try: compare = json.loads(j)
    except Exception: compare = {"unparsed": txt[-2000:]}
rec = {"commit": commit, "profile_requested": pf.get("requested"), "profile_chosen": pf.get("chosen"), "result": result,
       "stages": st, "evidence": compare, "environment_metadata": env}
envblob = json.dumps(env, sort_keys=True).encode()
rec["environment_identity_sha256"] = hashlib.sha256(envblob).hexdigest()
json.dump(rec, open(os.path.join(W, "run_record.json"), "w"), indent=1)
print(json.dumps({k: rec[k] for k in ("commit", "profile_requested", "profile_chosen", "result", "environment_identity_sha256")}, indent=1))
for n, s in st.items(): print(f"  {s['status']:11s} {n} ({s['seconds']}s)")
if compare and isinstance(compare, dict) and "verified" in compare:
    print(f"  evidence verified={len(compare['verified'])} not_in_profile={compare['not_in_profile']} failures={compare['failures']}")
sys.exit({"PASS": 0, "FAIL": 1, "UNSUPPORTED": 3}[result])
