#!/usr/bin/env python3
"""RLT-DSC-002c K4 — dependency preflight.

Profiles (each includes the previous):
  lean  Lean gates, identities, Lean evidence, decoder cross-checks, controls.
        Needs: git, python3 >= 3.8, bash, grep, Lean 4.15.0 + lake via elan
  core  + RLT-DSC-001 compiled harnesses. Needs: g++ (C++11)
  full  + baseline curecoind build and real-binary differential.
        Needs: make, objcopy, Boost (system, filesystem, program_options, thread),
        OpenSSL (ssl, crypto), Berkeley DB C++ (db_cxx), zlib — each proved by a
        compile-and-link probe, not by package names.
Exit 0: requested profile satisfied (or, for 'auto', the chosen profile).
Exit 3: unsupported environment for the requested profile (a mathematical or
        evidence result is never reported with this code).
Usage: preflight.py [--profile lean|core|full|auto] [--json OUT]
"""
import argparse, json, os, platform, shutil, subprocess, sys, tempfile
TOOLCHAIN = "leanprover/lean4:v4.15.0"
ORDER = ["lean", "core", "full"]

def cmd(args, env=None):
    try:
        p = subprocess.run(args, capture_output=True, text=True, env=env, timeout=120)
        return p.returncode, (p.stdout + p.stderr).strip()
    except Exception as ex:
        return 127, str(ex)

def probe_link(name, code, libs):
    if not shutil.which("g++"): return False, "g++ missing"
    with tempfile.TemporaryDirectory() as t:
        src = os.path.join(t, "p.cpp"); open(src, "w").write(code)
        rc, out = cmd(["g++", "-std=c++11", src, "-o", os.path.join(t, "p")] + libs)
        errs = [l.strip() for l in out.splitlines() if "error" in l]
        return rc == 0, ("ok" if rc == 0 else (errs[0] if errs else (out.splitlines()[-1] if out else f"exit {rc}")))

def checks():
    env = {**os.environ, "ELAN_TOOLCHAIN": TOOLCHAIN}
    res = []
    def add(profile, name, ok, detail): res.append({"profile": profile, "name": name, "ok": bool(ok), "detail": detail})
    rc, out = cmd(["git", "--version"]); add("lean", "git", rc == 0, out)
    rc2, _ = cmd(["git", "ls-tree", "--format=%(path)", "HEAD"]); add("info", "git ls-tree --format (legacy pipelines only)", rc2 == 0, "supported" if rc2 == 0 else "absent: legacy run_all.sh scripts are unsupported; RLT-DSC-002c uses tree_listing.py")
    add("lean", "python3 >= 3.8", sys.version_info >= (3, 8), platform.python_version())
    for t in ("bash", "grep", "sed", "awk"): add("lean", t, shutil.which(t), shutil.which(t) or "missing")
    rc, out = cmd(["elan", "toolchain", "list"]); add("lean", "elan", rc == 0, out.replace("\n", "; ") if rc == 0 else "missing")
    add("lean", f"toolchain {TOOLCHAIN} installed", rc == 0 and TOOLCHAIN in out, "installed" if TOOLCHAIN in out else "missing: elan toolchain install " + TOOLCHAIN)
    rc, out = cmd(["lean", "--version"], env); add("lean", "lean 4.15.0 selected via ELAN_TOOLCHAIN", rc == 0 and "version 4.15.0" in out, out)
    rc, out = cmd(["lake", "--version"], env); add("lean", "lake (Lean 4.15.0)", rc == 0 and "4.15.0" in out, out)
    rc, out = cmd(["lean", "--version"]); add("info", "operator default lean (left unchanged)", True, out if rc == 0 else "none")
    rc, out = cmd(["g++", "--version"]); add("core", "g++", rc == 0, out.splitlines()[0] if rc == 0 else "missing")
    ok, d = probe_link("c++11", "#include <vector>\nint main(){std::vector<int> v{1};return v.size()-1;}\n", []); add("core", "g++ C++11 compile", ok, d)
    for t in ("make", "objcopy"): add("full", t, shutil.which(t), shutil.which(t) or "missing")
    ok, d = probe_link("boost", "#include <boost/filesystem.hpp>\n#include <boost/thread.hpp>\n#include <boost/program_options.hpp>\nint main(){boost::filesystem::path p(\"x\");boost::program_options::options_description o;return 0;}\n",
                       ["-lboost_system", "-lboost_filesystem", "-lboost_program_options", "-lboost_thread", "-lpthread"]); add("full", "Boost (system, filesystem, program_options, thread)", ok, d)
    ok, d = probe_link("openssl", "#include <openssl/ssl.h>\n#include <openssl/bn.h>\nint main(){BIGNUM*b=BN_new();BN_free(b);return 0;}\n", ["-lssl", "-lcrypto"]); add("full", "OpenSSL development (ssl, crypto)", ok, d)
    ok, d = probe_link("bdb", "#include <db_cxx.h>\nint main(){return DB_VERSION_MAJOR>0?0:1;}\n", ["-ldb_cxx"]); add("full", "Berkeley DB C++ (db_cxx)", ok, d)
    ok, d = probe_link("zlib", "#include <zlib.h>\nint main(){return zlibVersion()?0:1;}\n", ["-lz"]); add("full", "zlib", ok, d)
    return res

def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--profile", default="auto", choices=ORDER + ["auto"]); ap.add_argument("--json")
    a = ap.parse_args(); res = checks()
    satisfied = [p for p in ORDER if all(r["ok"] for r in res if r["profile"] in ORDER[:ORDER.index(p) + 1])]
    chosen = (satisfied[-1] if satisfied else None) if a.profile == "auto" else a.profile
    supported = chosen in satisfied
    need = ORDER[:ORDER.index(chosen) + 1] if chosen else ORDER[:1]
    missing = [r["name"] for r in res if r["profile"] in need and not r["ok"]]
    rep = {"requested": a.profile, "chosen": chosen, "satisfied_profiles": satisfied, "supported": supported, "missing": missing,
           "os": open("/etc/os-release").read().split("PRETTY_NAME=")[1].split("\n")[0].strip('"') if os.path.exists("/etc/os-release") else platform.platform(),
           "checks": res}
    for r in res: print(f"{'ok  ' if r['ok'] else ('info' if r['profile'] == 'info' else 'MISS')} [{r['profile']}] {r['name']}: {r['detail']}")
    print(f"satisfied profiles: {satisfied or 'none'}; requested={a.profile} chosen={chosen} -> {'SUPPORTED' if supported else 'UNSUPPORTED ENVIRONMENT'}")
    if missing: print("missing for requested profile: " + "; ".join(missing))
    if a.json: json.dump(rep, open(a.json, "w"), indent=1)
    sys.exit(0 if supported else 3)

if __name__ == "__main__":
    main()
