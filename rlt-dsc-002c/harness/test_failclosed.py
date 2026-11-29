#!/usr/bin/env python3
"""RLT-DSC-002c K5 regression tests: failed subprocesses never yield evidence.

Each test runs in a fresh scratch clone of the repository with a PATH shim.
  R1 reproduction: the LEGACY rlt-dsc-001/run_all.sh with a git that lacks
     `ls-tree --format` (Git < 2.36 behaviour) exits 0 and records the SHA-256
     of empty input as tree_listing_sha256 (the reported VPS defect).
  F1 regen_2c.py dsc001 under the same Git limitation: correct digest.
  F2 regen_2c.py dsc001 with every git call failing: exit 1, nothing published.
  F3 regen_2c.py dsc001 with g++ failing after the manifest step: exit 1, nothing
     published (no partial generator output).
  F4 regen_2c.py dsc002_lean with lake failing: exit 1, nothing published.
  F5 regen_2c.py dsc002_lean with grep failing (exit 2): exit 1 — the legacy
     `grep … || echo "none found"` pattern would have recorded "none found".
  F6 Out.emit rejects empty data and data containing the empty-input digest.
Usage: test_failclosed.py <repo root>"""
import hashlib, importlib.util, os, shutil, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); repo = os.path.abspath(sys.argv[1])
EMPTY = hashlib.sha256(b"").hexdigest(); GOOD = "0bc90bd7b2c518984b616d51d5ecebdb87bd68a13777a9ccc914c5932146aa4a"
fails = 0
def check(name, ok, detail=""):
    global fails; fails += not ok; print(f"{'ok  ' if ok else 'FAIL'} {name}{(': ' + detail) if detail else ''}")

def shim(d, name, body):
    os.makedirs(d, exist_ok=True); p = os.path.join(d, name); open(p, "w").write("#!/bin/sh\n" + body); os.chmod(p, 0o755)

REAL_GIT = shutil.which("git")
OLD_GIT = f'for a in "$@"; do case "$a" in --format*) echo "error: unknown option \\`format=%(objectname) %(path)\'" >&2; exit 129;; esac; done\nexec {REAL_GIT} "$@"\n'

with tempfile.TemporaryDirectory() as t:
    clone = os.path.join(t, "repo")
    subprocess.run(["git", "clone", "-q", "--no-hardlinks", repo, clone], check=True)
    subprocess.run(["git", "-C", clone, "checkout", "-q", "--detach", subprocess.run(["git", "-C", repo, "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()], check=True)
    # tests must use the scripts under test from the working tree
    for sub in ("rlt-dsc-002c",):
        shutil.rmtree(os.path.join(clone, sub), ignore_errors=True); shutil.copytree(os.path.join(repo, sub), os.path.join(clone, sub))
    oldgit = os.path.join(t, "oldgit"); shim(oldgit, "git", OLD_GIT)
    env_old = {**os.environ, "PATH": oldgit + ":" + os.environ["PATH"]}
    # R1 legacy reproduction (in its own scratch copy; legacy script writes into the tree)
    leg = os.path.join(t, "legacy"); subprocess.run(["git", "clone", "-q", "--no-hardlinks", clone, leg], check=True)
    p = subprocess.run(["bash", "rlt-dsc-001/run_all.sh"], cwd=leg, env=env_old, capture_output=True, text=True)
    man = open(os.path.join(leg, "rlt-dsc-001/results/baseline_manifest.txt")).read()
    check("R1 legacy run_all.sh exits 0 with git lacking --format and records the empty-input digest",
          p.returncode == 0 and f"tree_listing_sha256 {EMPTY}" in man, f"exit={p.returncode}")
    regen = os.path.join(clone, "rlt-dsc-002c/harness/regen_2c.py")
    def rg(out, gens, env):
        return subprocess.run([sys.executable, "-I", regen, "--out", out] + gens, cwd=clone, env=env, capture_output=True, text=True)
    def files(d): return sorted(os.path.relpath(os.path.join(r, f), d) for r, _, fs in os.walk(d) for f in fs)
    o = os.path.join(t, "o1"); p = rg(o, ["dsc001"], env_old)
    m = open(os.path.join(o, "rlt-dsc-001/results/baseline_manifest.txt")).read() if p.returncode == 0 else ""
    check("F1 regen dsc001 under Git<2.36 behaviour gives the pinned digest", p.returncode == 0 and f"tree_listing_sha256 {GOOD}" in m, p.stdout.strip().splitlines()[0] if p.stdout else p.stderr[-200:])
    bad = os.path.join(t, "badgit"); shim(bad, "git", "echo 'simulated git failure' >&2\nexit 128\n")
    o = os.path.join(t, "o2"); p = rg(o, ["dsc001"], {**os.environ, "PATH": bad + ":" + os.environ["PATH"]})
    check("F2 failing git: exit 1, nothing published", p.returncode == 1 and files(o) == [], f"exit={p.returncode} files={files(o)}")
    badgxx = os.path.join(t, "badgxx"); shim(badgxx, "g++", 'case "$1" in --version) echo "g++ (shim) 0.0"; exit 0;; esac\necho "simulated compiler failure" >&2\nexit 1\n')
    o = os.path.join(t, "o3"); p = rg(o, ["dsc001"], {**os.environ, "PATH": badgxx + ":" + os.environ["PATH"]})
    check("F3 failing g++ after manifest step: exit 1, no partial output", p.returncode == 1 and files(o) == [], f"exit={p.returncode} files={files(o)}")
    badlake = os.path.join(t, "badlake"); shim(badlake, "lake", "echo 'simulated lake failure' >&2\nexit 1\n")
    o = os.path.join(t, "o4"); p = rg(o, ["dsc002_lean"], {**os.environ, "PATH": badlake + ":" + os.environ["PATH"]})
    check("F4 failing lake: exit 1, nothing published", p.returncode == 1 and files(o) == [], f"exit={p.returncode} files={files(o)}")
    badgrep = os.path.join(t, "badgrep"); shim(badgrep, "grep", "echo 'grep: simulated I/O error' >&2\nexit 2\n")
    o = os.path.join(t, "o5"); p = rg(o, ["dsc002_lean"], {**os.environ, "PATH": badgrep + ":" + os.environ["PATH"]})
    legacy = subprocess.run(["bash", "-c", "grep -rnE 'sorry' rlt-dsc-002/lean/RltDsc || echo 'none found'"], cwd=clone,
                            env={**os.environ, "PATH": badgrep + ":" + os.environ["PATH"]}, capture_output=True, text=True)
    check("F5 grep error (exit 2) fails closed; legacy pattern would record 'none found'",
          p.returncode == 1 and files(o) == [] and legacy.stdout.strip() == "none found", f"exit={p.returncode} legacy={legacy.stdout.strip()!r}")
    spec = importlib.util.spec_from_file_location("regen", regen); rm = importlib.util.module_from_spec(spec); spec.loader.exec_module(rm)
    o = os.path.join(t, "o6"); os.makedirs(o); out = rm.Out(o); rejected = 0
    for data in (b"", f"tree_listing_sha256 {EMPTY}\n".encode()):
        try: out.emit("x/y.txt", data)
        except rm.GenError: rejected += 1
    check("F6 emit rejects empty data and the empty-input digest", rejected == 2 and files(o) == [])
print(f"# fails={fails}")
sys.exit(1 if fails else 0)
