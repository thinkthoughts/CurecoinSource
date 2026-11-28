#!/usr/bin/env bash
# RLT-DSC-002a P6 — specification-linked verification pipeline (local runner).
#
# Usage (from any checkout of the fork):  rlt-dsc-002a/ci/run_ci.sh [COMMIT]
#   COMMIT defaults to HEAD. The pipeline clones that exact commit into a fresh
#   temporary directory (isolated build dirs; no shared .lake, no shared
#   build-baseline worktree), records pinned identities, runs every stage,
#   compares regenerated evidence byte-for-byte with the committed evidence and
#   fails closed. The record is written to $W/ci_record.json and printed.
set -uo pipefail
SRC=$(git rev-parse --show-toplevel)
COMMIT=$(git -C "$SRC" rev-parse "${1:-HEAD}^{commit}") || { echo "unknown commit"; exit 2; }
W=$(mktemp -d "${TMPDIR:-/tmp}/rlt-dsc-ci.XXXXXX")
git clone -q --no-hardlinks "$SRC" "$W/repo" && git -C "$W/repo" checkout -q --detach "$COMMIT" || exit 2
cd "$W/repo"
export BASELINE_WORKTREE="$W/build-baseline" TMPDIR="$W/tmp" LC_ALL=C.UTF-8
mkdir -p "$TMPDIR"
REC="$W/ci_record.json"; : > "$W/stages.tsv"
stage() {  # name, command...
  local name=$1; shift; local t0=$(date +%s)
  ( "$@" ) > "$W/$name.log" 2>&1; local rc=$?
  printf '%s\t%s\t%s\n' "$name" "$rc" "$(( $(date +%s) - t0 ))" >> "$W/stages.tsv"
  echo "[$([ $rc -eq 0 ] && echo PASS || echo FAIL)] $name (rc=$rc)"
}
same() { git diff --exit-code --stat -- "$@"; }   # regenerated evidence must equal committed evidence

# S0 identities
stage S0_identity bash -c '
  test "$(git rev-parse a3eb106715638e316eb03af383dc27aad2e89536^{tree})" = fed743db72bbc8b4c63d07d098885176e85a442d &&
  test "$(cat rlt-dsc-002/lean/lean-toolchain)" = "leanprover/lean4:v4.15.0" &&
  lean --version | grep -q "version 4.15.0" && g++ --version | head -1 && python3 --version &&
  dpkg-query -W -f="\${Package} \${Version}\n" libboost-all-dev libssl-dev libdb++-dev'
# S1 upstream source preserved (research paths excluded)
stage S1_upstream_unchanged bash -c '
  n=$(git diff --name-only a3eb106715638e316eb03af383dc27aad2e89536 HEAD -- . ":!rlt-dsc-001" ":!rlt-dsc-002" ":!rlt-dsc-002a" ":!RLT-DSC-*.md" | wc -l); echo "changed=$n"; test "$n" = 0'
# S2 RLT-DSC-001 evidence reproduces
stage S2_dsc001_evidence bash -c 'rlt-dsc-001/run_all.sh && git diff --exit-code -- rlt-dsc-001/results'
# S3 RLT-DSC-002 evidence reproduces (Lean V1-V5, baseline node build, 3-way differential)
stage S3_dsc002_evidence bash -c 'rlt-dsc-002/run_all.sh && git diff --exit-code -- rlt-dsc-002/results'
# S4 F1 decoder cross-check reproduces
stage S4_f1_crosscheck bash -c 'python3 -I rlt-dsc-002a/harness/f1_decoder_crosscheck.py rlt-dsc-002/lean > rlt-dsc-002a/results/f1_decoder_crosscheck.txt && git diff --exit-code -- rlt-dsc-002a/results/f1_decoder_crosscheck.txt'
# S5 verification gate (positive control)
stage S5_gate bash -c 'python3 -I rlt-dsc-002a/gate/gate.py'
# S6 adversarial negative controls (each must fail with its expected code)
stage S6_negative_controls bash -c 'python3 -I rlt-dsc-002a/gate/negative_controls.py > rlt-dsc-002a/results/negative_controls.txt && git diff --exit-code -- rlt-dsc-002a/results/negative_controls.txt'

python3 -I - "$W/stages.tsv" "$COMMIT" "$(git rev-parse HEAD^{tree})" > "$REC" <<'PY'
import json, sys
rows = [l.rstrip("\n").split("\t") for l in open(sys.argv[1]) if l.strip()]
st = {n: {"rc": int(rc), "seconds": int(s), "ok": rc == "0"} for n, rc, s in rows}
expected = ["S0_identity", "S1_upstream_unchanged", "S2_dsc001_evidence", "S3_dsc002_evidence",
            "S4_f1_crosscheck", "S5_gate", "S6_negative_controls"]
ok = [n for n in expected if n in st] == expected and all(st[n]["ok"] for n in expected)
print(json.dumps({"commit": sys.argv[2], "tree": sys.argv[3], "stages": st, "result": "PASS" if ok else "FAIL"}, indent=1))
PY
cat "$REC"; echo "workdir: $W"
grep -q '"result": "PASS"' "$REC"
