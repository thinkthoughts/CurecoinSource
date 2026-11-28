#!/usr/bin/env bash
# Reproduce RLT-DSC-002 evidence. From the repository root: rlt-dsc-002/run_all.sh
# Needs: elan/Lean 4.15 (lean-toolchain pinned), g++, python3,
#        libboost-all-dev libssl-dev libdb++-dev for the baseline node build.
set -euo pipefail
ROOT=$(git rev-parse --show-toplevel); cd "$ROOT"
R=rlt-dsc-002/results; mkdir -p $R
rlt-dsc-001/run_all.sh | grep -v "^upstream_files_changed" > $R/rlt-dsc-001-rerun.txt   # previous evidence still reproduces (its file-change count predates rlt-dsc-002 paths; the count below supersedes it)
( cd rlt-dsc-002/lean && lake build 2>&1 | tail -1 ) > $R/lean_build.txt
cat > /tmp/rlt-dsc-002-axioms.lean <<'LEAN'
import RltDsc
#print axioms RltDsc.V1.decode_encode
#print axioms RltDsc.V1.encode_injective
#print axioms RltDsc.V1.encode_count
#print axioms RltDsc.V1.encode_payload_length
#print axioms RltDsc.V2.reachable_pow_subsidy
#print axioms RltDsc.V2.table_floor_half
#print axioms RltDsc.V2.reward_tail
#print axioms RltDsc.V3.ratePost_range
#print axioms RltDsc.V3.ratePost_mono
#print axioms RltDsc.V3.ratePost_is_loop
#print axioms RltDsc.V4.no_overflow_from_inputs
#print axioms RltDsc.V4.threshold_post_exact
#print axioms RltDsc.V5.supply_telescopes
#print axioms RltDsc.V5.pos_fees_destroyed
#print axioms RltDsc.V5.pow_delta_bound
LEAN
( cd rlt-dsc-002/lean && lake env lean /tmp/rlt-dsc-002-axioms.lean ) > $R/lean_axioms.txt
grep -rnE "sorry|admit|native_decide|^axiom" rlt-dsc-002/lean/RltDsc > $R/lean_forbidden_scan.txt || echo "none found" > $R/lean_forbidden_scan.txt
BIN=$(rlt-dsc-002/harness/build_baseline.sh | tail -1)
python3 -I rlt-dsc-002/harness/differential_pos.py "$BIN" rlt-dsc-002/lean > $R/differential_pos.txt
sha256sum rlt-dsc-002/lean/RltDsc/*.lean rlt-dsc-002/lean/lean-toolchain > $R/lean_sha256.txt
echo "upstream_files_changed_vs_baseline $(git diff --name-only a3eb106715638e316eb03af383dc27aad2e89536 -- . ':!rlt-dsc-001' ':!rlt-dsc-002' ':!RLT-DSC-001-SOURCE-ASSESSMENT.md' ':!RLT-DSC-002-*.md' | wc -l)"
tail -1 $R/differential_pos.txt; cat $R/lean_build.txt; cat $R/lean_forbidden_scan.txt
