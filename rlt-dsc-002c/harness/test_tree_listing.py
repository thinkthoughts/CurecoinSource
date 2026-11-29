#!/usr/bin/env python3
"""RLT-DSC-002c K1/K5 regression tests for tree_listing.py.

T1 baseline: listing bytes and SHA-256 equal the committed RLT-DSC-001 value.
T2 quoting:  on a synthetic repository with awkward path bytes, output equals
             `git ls-tree -r --format='%(objectname) %(path)'` (run only when the
             local Git supports --format; otherwise reported as skipped).
T3 fail-closed: unknown revision, failing git, empty tree -> exit 1, empty stdout.
Usage: test_tree_listing.py <repo root>"""
import hashlib, os, subprocess, sys, tempfile
here = os.path.dirname(os.path.abspath(__file__)); TL = os.path.join(here, "tree_listing.py")
repo = sys.argv[1]; BASE = "a3eb106715638e316eb03af383dc27aad2e89536"
EXPECT = "0bc90bd7b2c518984b616d51d5ecebdb87bd68a13777a9ccc914c5932146aa4a"
fails = 0
def run(args, env=None, cwd=None):
    return subprocess.run([sys.executable, "-I", TL] + args, capture_output=True, env=env, cwd=cwd)
def check(name, ok, detail=""):
    global fails; fails += not ok; print(f"{'ok  ' if ok else 'FAIL'} {name}{(': ' + detail) if detail else ''}")

p = run(["--repo", repo, BASE])
check("T1 baseline listing digest", p.returncode == 0 and hashlib.sha256(p.stdout).hexdigest() == EXPECT and p.stdout.count(b"\n") == 390,
      hashlib.sha256(p.stdout).hexdigest())

has_format = subprocess.run(["git", "-C", repo, "ls-tree", "--format=%(path)", BASE], capture_output=True).returncode == 0
with tempfile.TemporaryDirectory() as t:
    subprocess.run(["git", "init", "-q", t], check=True)
    names = [b"plain.txt", b"with space.txt", b"tab\there", b"new\nline", b'quote"d', b"back\\slash", "café.md".encode(),
             b"del\x7f", b"bell\x07", b"-leading-dash", b"dir/sub/deep.txt", "日本.txt".encode()]
    for n in names:
        path = os.path.join(t.encode(), n); os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, "wb").write(n + b"\n")
    env = {**os.environ, "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@example.invalid",
           "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.invalid"}
    subprocess.run(["git", "-C", t, "add", "-A"], check=True)
    subprocess.run(["git", "-C", t, "commit", "-qm", "x"], check=True, env=env)
    mine = run(["--repo", t, "HEAD"])
    fixture = os.path.join(here, "..", "registry", "tree_listing_fixture.bin")
    if os.environ.get("RLT_RECORD_FIXTURE") == "1" and has_format:
        ref = subprocess.run(["git", "-C", t, "ls-tree", "-r", "HEAD", "--format=%(objectname) %(path)"], capture_output=True, check=True).stdout
        open(fixture, "wb").write(ref)
    fx = open(fixture, "rb").read()
    check(f"T2a quoting equals the committed Git-2.43 --format fixture ({len(names)} awkward paths; every Git version)",
          mine.returncode == 0 and mine.stdout == fx, hashlib.sha256(fx).hexdigest()[:16])
    if has_format:
        ref = subprocess.run(["git", "-C", t, "ls-tree", "-r", "HEAD", "--format=%(objectname) %(path)"], capture_output=True, check=True).stdout
        check(f"T2b quoting equals live git --format on {len(names)} awkward paths", mine.returncode == 0 and mine.stdout == ref)
    else:
        nl = mine.stdout.count(b"\n")
        print(f"skip T2b live comparison (local git lacks --format); listing produced exit={mine.returncode} lines={nl}")
    p = run(["--repo", t, "no-such-revision"])
    check("T3a unknown revision fails closed", p.returncode == 1 and p.stdout == b"")
    empty = subprocess.run(["git", "-C", t, "mktree"], input=b"", capture_output=True, check=True).stdout.decode().strip()
    p = run(["--repo", t, empty])
    check("T3b empty tree fails closed (no empty-input digest)", p.returncode == 1 and p.stdout == b"")
    fake = os.path.join(t, "fakebin"); os.makedirs(fake)
    open(os.path.join(fake, "git"), "w").write("#!/bin/sh\necho 'simulated git failure' >&2\nexit 128\n"); os.chmod(os.path.join(fake, "git"), 0o755)
    p = run(["--repo", repo, BASE], env={**os.environ, "PATH": fake + ":" + os.environ["PATH"]})
    check("T3c failing git subprocess fails closed", p.returncode == 1 and p.stdout == b"")
    p = run(["--repo", repo, "--sha256", BASE], env={**os.environ, "PATH": fake + ":" + os.environ["PATH"]})
    check("T3d failing git with --sha256 prints no digest", p.returncode == 1 and p.stdout == b"")
print(f"git_supports_format={has_format}")
print(f"# fails={fails}")
sys.exit(1 if fails else 0)
