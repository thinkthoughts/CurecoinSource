#!/usr/bin/env python3
"""RLT-DSC-002c K2/K5 — fail-closed, out-of-tree regeneration of committed evidence.

Regenerates the evidence files of the selected generators into OUT (never into
the repository), using the same commands as the legacy run_all.sh scripts but:
  * every subprocess's exit status is checked (no `$( … )` swallowing);
  * the tree listing uses tree_listing.py (Git-version independent, K1);
  * `grep` exit 1 (no match) is distinguished from exit 2 (error);
  * an output is written atomically only after its generator succeeded;
  * empty outputs and the empty-input SHA-256 digest are rejected.
Usage: regen_2c.py --out OUT GENERATOR [GENERATOR ...]
Generators: dsc001 dsc002_lean dsc002_differential dsc002a_f1 dsc002a_controls
            dsc002b_records   (dsc002b_controls is produced by controls_2c.py)
"""
import argparse, glob, hashlib, os, shutil, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
LEAN = os.path.join(REPO, "rlt-dsc-002", "lean")
BASE = "a3eb106715638e316eb03af383dc27aad2e89536"
EMPTY_SHA256 = hashlib.sha256(b"").hexdigest()

class GenError(RuntimeError): pass

def run(cmd, cwd=REPO, env=None, ok=(0,), stdin=None):
    p = subprocess.run(cmd, cwd=cwd, env=env, capture_output=True, input=stdin)
    if p.returncode not in ok:
        raise GenError(f"{' '.join(cmd)} exited {p.returncode}: {(p.stdout + p.stderr).decode(errors='replace')[-1500:]}")
    return p

class Out:
    def __init__(self, root): self.root = root; self.written = []
    def emit(self, rel, data: bytes):
        if not data: raise GenError(f"{rel}: empty output")
        if EMPTY_SHA256.encode() in data: raise GenError(f"{rel}: contains the SHA-256 of empty input (failed upstream command)")
        path = os.path.join(self.root, rel); os.makedirs(os.path.dirname(path), exist_ok=True)
        fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path))
        with os.fdopen(fd, "wb") as f: f.write(data)
        os.replace(tmp, path); self.written.append(rel)

def gen_dsc001(out):
    R = "rlt-dsc-001/results"
    commit = run(["git", "rev-parse", BASE + "^{commit}"]).stdout.decode().strip()
    tree = run(["git", "rev-parse", BASE + "^{tree}"]).stdout.decode().strip()
    lst = run([sys.executable, "-I", os.path.join(HERE, "tree_listing.py"), "--repo", REPO, BASE]).stdout
    lines = [f"commit {commit}", f"tree {tree}", f"tracked_files {lst.count(bytes([10]))}",
             f"tree_listing_sha256 {hashlib.sha256(lst).hexdigest()}"]
    for f in ["src/main.cpp", "src/main.h", "src/kernel.cpp", "src/wallet.cpp", "src/wallet.h", "src/util.h", "src/init.cpp",
              "src/checkpoints.cpp", "src/alert.cpp", "src/qt/curecoingui.cpp"]:
        lines.append(f"sha256 {hashlib.sha256(run(['git', 'show', BASE + ':' + f]).stdout).hexdigest()} {f}")
    gxx = run(["g++", "--version"]).stdout.decode().splitlines()[0]
    py = run(["python3", "--version"]).stdout.decode().strip() or run(["python3", "--version"]).stderr.decode().strip()
    lines.append(f"toolchain {gxx} | {py}")
    out.emit(f"{R}/baseline_manifest.txt", ("\n".join(lines) + "\n").encode())
    with tempfile.TemporaryDirectory() as b:
        sigs = {"extracted_GetProofOfWorkReward.inc": ("src/main.cpp", "int64 GetProofOfWorkReward(int nHeight, int64 nFees, uint256 prevHash)"),
                "extracted_SendRegistrationTx.inc": ("src/wallet.cpp", "std::string CWallet::SendRegistrationTx(const std::string& username, std::string& strError)")}
        for inc, (src, sig) in sigs.items():
            data = run(["bash", "rlt-dsc-001/harness/extract_fn.sh", src, sig]).stdout
            open(os.path.join(b, inc), "wb").write(data)
        ex = "".join(f"{hashlib.sha256(open(os.path.join(b, i), 'rb').read()).hexdigest()}  {i}\n" for i in sorted(sigs))
        out.emit(f"{R}/extracted_sha256.txt", ex.encode())
        res = {}
        for h in ("pow_reward", "constants", "registration"):
            run(["g++", "-std=c++11", "-O1", "-Wall", "-I" + b, f"rlt-dsc-001/harness/{h}_harness.cpp", "-o", os.path.join(b, h)])
            res[h] = run([os.path.join(b, h)]).stdout
            out.emit(f"{R}/{h}.txt", res[h])
        res["pos_reward"] = run(["python3", "-I", "rlt-dsc-001/harness/pos_checks.py"]).stdout
        out.emit(f"{R}/pos_reward.txt", res["pos_reward"])
        pw = os.path.join(b, "pow_reward.txt"); open(pw, "wb").write(res["pow_reward"])
        res["emission"] = run(["python3", "-I", "rlt-dsc-001/harness/emission_checks.py", pw]).stdout
        out.emit(f"{R}/emission.txt", res["emission"])
    # legacy rerun record: baseline_commit + `grep -h "^# .*fails" results/*.txt` + completion line
    summary = []
    for name in sorted(["baseline_manifest", "constants", "emission", "extracted_sha256", "pos_reward", "pow_reward", "registration"]):
        data = open(os.path.join(out.root, R, name + ".txt"), "rb").read().decode()
        summary += [l for l in data.splitlines() if l.startswith("# ") and "fails" in l]
    out.emit("rlt-dsc-002/results/rlt-dsc-001-rerun.txt",
             ("\n".join([f"baseline_commit {commit}"] + summary + ["all harnesses completed"]) + "\n").encode())

AXIOMS = ["RltDsc.V1.decode_encode", "RltDsc.V1.encode_injective", "RltDsc.V1.encode_count", "RltDsc.V1.encode_payload_length",
          "RltDsc.V2.reachable_pow_subsidy", "RltDsc.V2.table_floor_half", "RltDsc.V2.reward_tail", "RltDsc.V3.ratePost_range",
          "RltDsc.V3.ratePost_mono", "RltDsc.V3.ratePost_is_loop", "RltDsc.V4.no_overflow_from_inputs", "RltDsc.V4.threshold_post_exact",
          "RltDsc.V5.supply_telescopes", "RltDsc.V5.pos_fees_destroyed", "RltDsc.V5.pow_delta_bound"]

def gen_dsc002_lean(out):
    R = "rlt-dsc-002/results"
    p = run(["lake", "build"], cwd=LEAN)
    tail = (p.stdout + p.stderr).decode().strip().splitlines()[-1]
    out.emit(f"{R}/lean_build.txt", (tail + "\n").encode())
    with tempfile.NamedTemporaryFile("w", suffix=".lean", delete=False) as f:
        f.write("import RltDsc\n" + "".join(f"#print axioms {a}\n" for a in AXIOMS)); lf = f.name
    try: out.emit(f"{R}/lean_axioms.txt", run(["lake", "env", "lean", lf], cwd=LEAN).stdout)
    finally: os.unlink(lf)
    g = run(["grep", "-rnE", "sorry|admit|native_decide|^axiom", "rlt-dsc-002/lean/RltDsc"], ok=(0, 1))
    out.emit(f"{R}/lean_forbidden_scan.txt", g.stdout if g.returncode == 0 else b"none found\n")
    files = sorted(glob.glob("rlt-dsc-002/lean/RltDsc/*.lean", root_dir=REPO)) + ["rlt-dsc-002/lean/lean-toolchain"]
    out.emit(f"{R}/lean_sha256.txt", "".join(f"{hashlib.sha256(open(os.path.join(REPO, x), 'rb').read()).hexdigest()}  {x}\n" for x in files).encode())

def gen_dsc002_differential(out):
    p = run(["bash", "rlt-dsc-002/harness/build_baseline.sh"])
    binary = p.stdout.decode().strip().splitlines()[-1]
    if not os.access(binary, os.X_OK): raise GenError(f"baseline harness binary missing: {binary}")
    out.emit("rlt-dsc-002/results/differential_pos.txt",
             run(["python3", "-I", "rlt-dsc-002/harness/differential_pos.py", binary, "rlt-dsc-002/lean"]).stdout)

def gen_dsc002a_f1(out):
    out.emit("rlt-dsc-002a/results/f1_decoder_crosscheck.txt",
             run(["python3", "-I", "rlt-dsc-002a/harness/f1_decoder_crosscheck.py", "rlt-dsc-002/lean"]).stdout)

def gen_dsc002a_controls(out):
    out.emit("rlt-dsc-002a/results/negative_controls.txt", run(["python3", "-I", "rlt-dsc-002a/gate/negative_controls.py"]).stdout)

def gen_dsc002b_records(out):
    R = "rlt-dsc-002b/results"
    run(["lake", "build", "RltDsc", "RltDsc002a", "RltDsc002b", "RltDscGate"], cwd=LEAN)
    out.emit(f"{R}/crosscheck_2b.txt", run(["python3", "-I", "rlt-dsc-002b/harness/crosscheck_2b.py", "rlt-dsc-002/lean"]).stdout)
    out.emit(f"{R}/identity_summary.txt", run(["python3", "-I", "rlt-dsc-002b/harness/identity_summary.py", "rlt-dsc-002/lean"]).stdout)
    out.emit(f"{R}/doc_lint.txt", run(["python3", "-I", "rlt-dsc-002b/harness/doc_lint.py", "RLT-DSC-002b-REPORT.md"]).stdout)

GENS = {"dsc001": gen_dsc001, "dsc002_lean": gen_dsc002_lean, "dsc002_differential": gen_dsc002_differential,
        "dsc002a_f1": gen_dsc002a_f1, "dsc002a_controls": gen_dsc002a_controls, "dsc002b_records": gen_dsc002b_records}

def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--out", required=True); ap.add_argument("gens", nargs="+"); a = ap.parse_args()
    root = os.path.abspath(a.out); os.makedirs(root, exist_ok=True); status = 0; published = []
    for g in a.gens:
        if g not in GENS: print(f"unknown generator {g}", file=sys.stderr); sys.exit(2)
        # all-or-nothing per generator: files are staged and published only if the generator succeeds
        stage = tempfile.mkdtemp(prefix=f".staging-{g}-", dir=root); out = Out(stage)
        try:
            GENS[g](out)
            for rel in out.written:
                dst = os.path.join(root, rel); os.makedirs(os.path.dirname(dst), exist_ok=True)
                os.replace(os.path.join(stage, rel), dst); published.append(rel)
            print(f"ok   {g}")
        except Exception as ex:
            status = 1; print(f"FAIL {g}: {ex} (nothing published for {g})")
        finally:
            shutil.rmtree(stage, ignore_errors=True)
    print("published: " + " ".join(published))
    sys.exit(status)

if __name__ == "__main__":
    main()
