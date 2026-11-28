#!/usr/bin/env bash
# RLT-DSC-002b isolated verification pipeline (supersedes rlt-dsc-002a/ci/run_ci.sh,
# which is retained and re-run at its own commit in S9).
# Usage: rlt-dsc-002b/ci/run_ci_2b.sh [COMMIT]   (default HEAD)
set -uo pipefail
SRC=$(git rev-parse --show-toplevel)
COMMIT=$(git -C "$SRC" rev-parse "${1:-HEAD}^{commit}") || { echo "unknown commit"; exit 2; }
W=$(mktemp -d "${TMPDIR:-/tmp}/rlt-dsc-ci2b.XXXXXX")
git clone -q --no-hardlinks "$SRC" "$W/repo" && git -C "$W/repo" checkout -q --detach "$COMMIT" || exit 2
cd "$W/repo"
export BASELINE_WORKTREE="$W/build-baseline" TMPDIR="$W/tmp" LC_ALL=C.UTF-8
mkdir -p "$TMPDIR"; : > "$W/stages.tsv"
stage() { local name=$1; shift; local t0=$(date +%s)
  ( "$@" ) > "$W/$name.log" 2>&1; local rc=$?
  printf '%s\t%s\t%s\n' "$name" "$rc" "$(( $(date +%s) - t0 ))" >> "$W/stages.tsv"
  echo "[$([ $rc -eq 0 ] && echo PASS || echo FAIL)] $name (rc=$rc)"; }
R=rlt-dsc-002b/results
stage S0_identity bash -c '
  test "$(git rev-parse a3eb106715638e316eb03af383dc27aad2e89536^{tree})" = fed743db72bbc8b4c63d07d098885176e85a442d &&
  git cat-file -e 398958c8cde739327f6c6051ff1d44fa05e14d9b^{commit} &&
  test "$(cat rlt-dsc-002/lean/lean-toolchain)" = "leanprover/lean4:v4.15.0" && lean --version | grep -q "version 4.15.0" &&
  g++ --version | head -1 && python3 --version && dpkg-query -W -f="\${Package} \${Version}\n" libboost-all-dev libssl-dev libdb++-dev'
stage S1_upstream_unchanged bash -c '
  n=$(git diff --name-only a3eb106715638e316eb03af383dc27aad2e89536 HEAD -- . ":!rlt-dsc-001" ":!rlt-dsc-002" ":!rlt-dsc-002a" ":!rlt-dsc-002b" ":!RLT-DSC-*.md" | wc -l); echo "changed=$n"; test "$n" = 0'
stage S2_dsc001_evidence bash -c 'rlt-dsc-001/run_all.sh && git diff --exit-code -- rlt-dsc-001/results'
stage S3_dsc002_evidence bash -c 'rlt-dsc-002/run_all.sh && git diff --exit-code -- rlt-dsc-002/results'
stage S4_dsc002a_f1 bash -c 'python3 -I rlt-dsc-002a/harness/f1_decoder_crosscheck.py rlt-dsc-002/lean > rlt-dsc-002a/results/f1_decoder_crosscheck.txt && git diff --exit-code -- rlt-dsc-002a/results/f1_decoder_crosscheck.txt'
stage S5_dsc002a_gate bash -c 'python3 -I rlt-dsc-002a/gate/gate.py'
stage S6_dsc002b_records bash -c '
  ( cd rlt-dsc-002/lean && lake build RltDsc RltDsc002a RltDsc002b RltDscGate ) &&
  python3 -I rlt-dsc-002b/harness/crosscheck_2b.py rlt-dsc-002/lean > '"$R"'/crosscheck_2b.txt &&
  python3 -I rlt-dsc-002b/harness/identity_summary.py rlt-dsc-002/lean > '"$R"'/identity_summary.txt &&
  python3 -I rlt-dsc-002b/harness/doc_lint.py RLT-DSC-002b-REPORT.md > '"$R"'/doc_lint.txt &&
  git diff --exit-code -- '"$R"'/crosscheck_2b.txt '"$R"'/identity_summary.txt '"$R"'/doc_lint.txt'
stage S7_dsc002b_gate bash -c 'python3 -I rlt-dsc-002b/gate/gate2b.py'
stage S8_reproductions_and_controls bash -c 'python3 -I rlt-dsc-002b/harness/controls_2b.py &&
  git diff --exit-code -- '"$R"'/reproductions.txt '"$R"'/negative_controls_2b.txt'
stage S9_dsc002a_pipeline_at_b6c278c bash -c 'rlt-dsc-002a/ci/run_ci.sh b6c278cdcfaff849703f1a8fd82394a25102732a'
python3 -I - "$W/stages.tsv" "$COMMIT" "$(git rev-parse HEAD^{tree})" > "$W/ci_record_2b.json" <<'PY'
import json, sys
rows = [l.rstrip("\n").split("\t") for l in open(sys.argv[1]) if l.strip()]
st = {n: {"rc": int(rc), "seconds": int(s), "ok": rc == "0"} for n, rc, s in rows}
exp = ["S0_identity", "S1_upstream_unchanged", "S2_dsc001_evidence", "S3_dsc002_evidence", "S4_dsc002a_f1", "S5_dsc002a_gate",
       "S6_dsc002b_records", "S7_dsc002b_gate", "S8_reproductions_and_controls", "S9_dsc002a_pipeline_at_b6c278c"]
ok = [n for n in exp if n in st] == exp and all(st[n]["ok"] for n in exp)
print(json.dumps({"commit": sys.argv[2], "tree": sys.argv[3], "stages": st, "result": "PASS" if ok else "FAIL"}, indent=1))
PY
cat "$W/ci_record_2b.json"; echo "workdir: $W"
grep -q '"result": "PASS"' "$W/ci_record_2b.json"
