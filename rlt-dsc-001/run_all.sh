#!/usr/bin/env bash
# Reproduce RLT-DSC-001 evidence from a checkout of the pinned baseline plus this directory.
# Usage (from repository root): rlt-dsc-001/run_all.sh
set -euo pipefail
ROOT=$(git rev-parse --show-toplevel); cd "$ROOT"
D=rlt-dsc-001; B=$(mktemp -d)
echo "baseline_commit $(git rev-parse a3eb106715638e316eb03af383dc27aad2e89536^{commit})"
echo "upstream_files_changed_vs_baseline $(git diff --name-only a3eb106715638e316eb03af383dc27aad2e89536 -- . ':!rlt-dsc-001' ':!RLT-DSC-001-SOURCE-ASSESSMENT.md' | wc -l)"
{
  BASE=a3eb106715638e316eb03af383dc27aad2e89536
  echo "commit $(git rev-parse $BASE^{commit})"
  echo "tree $(git rev-parse $BASE^{tree})"
  echo "tracked_files $(git ls-tree -r $BASE | wc -l)"
  echo "tree_listing_sha256 $(git ls-tree -r $BASE --format='%(objectname) %(path)' | sha256sum | cut -d' ' -f1)"
  for f in src/main.cpp src/main.h src/kernel.cpp src/wallet.cpp src/wallet.h src/util.h src/init.cpp src/checkpoints.cpp src/alert.cpp src/qt/curecoingui.cpp; do
    echo "sha256 $(git show $BASE:$f | sha256sum | cut -d' ' -f1) $f"
  done
  echo "toolchain $(g++ --version | head -1) | $(python3 --version)"
} > $D/results/baseline_manifest.txt
$D/harness/extract_fn.sh src/main.cpp "int64 GetProofOfWorkReward(int nHeight, int64 nFees, uint256 prevHash)" > $B/extracted_GetProofOfWorkReward.inc
$D/harness/extract_fn.sh src/wallet.cpp "std::string CWallet::SendRegistrationTx(const std::string& username, std::string& strError)" > $B/extracted_SendRegistrationTx.inc
sha256sum $B/*.inc | sed "s|$B/||" > $D/results/extracted_sha256.txt
for h in pow_reward constants registration; do
  g++ -std=c++11 -O1 -Wall -I"$B" $D/harness/${h}_harness.cpp -o $B/$h
done
$B/pow_reward     > $D/results/pow_reward.txt
$B/constants      > $D/results/constants.txt
$B/registration   > $D/results/registration.txt
python3 -I $D/harness/pos_checks.py > $D/results/pos_reward.txt
python3 -I $D/harness/emission_checks.py $D/results/pow_reward.txt > $D/results/emission.txt
grep -h "^# .*fails" $D/results/*.txt
echo "all harnesses completed"
