#!/usr/bin/env bash
# RLT-DSC-002c portable verification pipeline.
#
# Usage: rlt-dsc-002c/ci/run_002c.sh [--profile auto|lean|core|full] [COMMIT]
#   lean : Lean gates, identities, Lean evidence, cross-checks, controls (no C++ needed)
#   core : lean + RLT-DSC-001 compiled harnesses (g++ only)
#   full : core + baseline curecoind build and real-binary differential (Boost, OpenSSL, BDB)
#   auto : the largest profile the preflight finds satisfied (default)
# Properties:
#   * Lean 4.15.0 is selected per process with ELAN_TOOLCHAIN (inherited by every
#     subprocess and nested clone); the operator's global elan default is never changed
#     and is recorded before and after the run.
#   * Preflight runs first; an unsatisfied profile exits 3 (unsupported environment).
#   * Committed evidence is never regenerated in place: gates check the pristine tree,
#     regeneration writes to $W/regen, and S10 fails if any tracked file changed.
#   * Exit 0 pass, 1 mathematical/evidence failure, 3 unsupported environment, 2 usage.
set -uo pipefail
PROFILE=auto; COMMIT=HEAD
while [ $# -gt 0 ]; do case "$1" in --profile) PROFILE=$2; shift 2;; -*) echo "usage"; exit 2;; *) COMMIT=$1; shift;; esac; done
SRC=$(git rev-parse --show-toplevel) || exit 2
COMMIT=$(git -C "$SRC" rev-parse "$COMMIT^{commit}") || { echo "unknown commit"; exit 2; }
W=$(mktemp -d "${TMPDIR:-/tmp}/rlt-dsc-002c.XXXXXX")
export ELAN_TOOLCHAIN=leanprover/lean4:v4.15.0 ELAN_HOME="${ELAN_HOME:-$HOME/.elan}" LC_ALL=C.UTF-8
DEFAULT_BEFORE=$(env -u ELAN_TOOLCHAIN bash -c 'cd / && lean --version 2>&1' | head -1)
git clone -q --no-hardlinks "$SRC" "$W/repo" && git -C "$W/repo" checkout -q --detach "$COMMIT" || exit 2
cd "$W/repo"
export BASELINE_WORKTREE="$W/build-baseline" TMPDIR="$W/tmp"; mkdir -p "$TMPDIR" "$W/regen"
H=rlt-dsc-002c/harness; : > "$W/stages.tsv"
stage() { local name=$1; shift; local t0=$(date +%s)
  ( "$@" ) > "$W/$name.log" 2>&1; local rc=$?
  printf '%s\t%s\t%s\n' "$name" "$rc" "$(( $(date +%s) - t0 ))" >> "$W/stages.tsv"
  echo "[$([ $rc -eq 0 ] && echo PASS || { [ $rc -eq 3 ] && echo UNSUPPORTED || echo FAIL; })] $name (rc=$rc)"; return $rc; }

stage S0_preflight python3 -I $H/preflight.py --profile "$PROFILE" --json "$W/preflight.json"
PF=$?
if [ $PF -ne 0 ]; then
  echo "preflight: unsupported environment for profile '$PROFILE' — no expensive stage run"; cat "$W/S0_preflight.log" | grep -E "^MISS|^satisfied|^missing"
  python3 -I $H/run_record.py "$W" "$COMMIT" "$DEFAULT_BEFORE" "$DEFAULT_BEFORE"; echo "workdir: $W"; exit 3
fi
CHOSEN=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["chosen"])' "$W/preflight.json")
case $CHOSEN in lean) LV=0;; core) LV=1;; full) LV=2;; esac
GENS="dsc002_lean dsc002a_f1 dsc002a_controls dsc002b_records"
[ $LV -ge 1 ] && GENS="dsc001 $GENS"
[ $LV -ge 2 ] && GENS="$GENS dsc002_differential"

stage S1_toolchain bash -c 'lean --version | grep -q "version 4.15.0" && lake --version | grep -q "Lean version 4.15.0" &&
  (cd rlt-dsc-002/lean && lean --version | grep -q "version 4.15.0") && echo "selected: $(lean --version)"'
stage S2_source_identity bash -c '
  set -e; B=a3eb106715638e316eb03af383dc27aad2e89536
  test "$(git rev-parse $B^{tree})" = fed743db72bbc8b4c63d07d098885176e85a442d
  set -- $(python3 -I rlt-dsc-002c/harness/tree_listing.py --sha256 $B)
  test "$1" = 0bc90bd7b2c518984b616d51d5ecebdb87bd68a13777a9ccc914c5932146aa4a && test "$2" = 390
  n=$(git diff --name-only $B HEAD -- . ":!rlt-dsc-001" ":!rlt-dsc-002" ":!rlt-dsc-002a" ":!rlt-dsc-002b" ":!rlt-dsc-002c" ":!RLT-DSC-*.md" | wc -l)
  echo "tree listing $1 entries=$2 upstream_changed=$n"; test "$n" = 0'
stage S3_evidence_registry python3 -I $H/evidence_2c.py check
stage S4_lean_build bash -c 'cd rlt-dsc-002/lean && lake build RltDsc RltDsc002a RltDsc002b RltDscSpec RltDscGate'
stage S5a_gate_002a python3 -I rlt-dsc-002a/gate/gate.py
stage S5b_gate_002b python3 -I rlt-dsc-002b/gate/gate2b.py
stage S6_regenerate python3 -I $H/regen_2c.py --out "$W/regen" $GENS
stage S7_controls python3 -I $H/controls_2c.py --out "$W/regen"
stage S8_compare python3 -I $H/evidence_2c.py compare "$W/regen" "$CHOSEN"
stage S9_tests bash -c "python3 -I $H/test_tree_listing.py . && python3 -I $H/test_failclosed.py ."
stage S10_pristine bash -c 'c=$(git status --porcelain --untracked-files=all); echo "${c:-clean}"; test -z "$c"'
DEFAULT_AFTER=$(env -u ELAN_TOOLCHAIN bash -c 'cd / && lean --version 2>&1' | head -1)
python3 -I $H/run_record.py "$W" "$COMMIT" "$DEFAULT_BEFORE" "$DEFAULT_AFTER"
RC=$?; echo "workdir: $W"; exit $RC
