#!/usr/bin/env bash
# Build the proposals branch and compare it against the pinned baseline.
# From the repository root on branch rlt-dsc-002-proposals: rlt-dsc-002/proposals/run_proposals.sh
set -euo pipefail
ROOT=$(git rev-parse --show-toplevel); cd "$ROOT"
BASE=a3eb106715638e316eb03af383dc27aad2e89536
P=rlt-dsc-002/proposals; R=$P/results; T=$(mktemp -d)
BASEBIN=$(rlt-dsc-002/harness/build_baseline.sh | tail -1)
BWT=${BASELINE_WORKTREE:-$ROOT/../build-baseline}
make -C src -f makefile.unix -j"$(nproc)" USE_UPNP=- curecoind > $T/build.log 2>&1
echo "proposals_build ok; src_tree $(git rev-parse HEAD:src)" > $R/build.txt
git diff --stat $BASE HEAD -- src README.md >> $R/build.txt
# P1: verbatim extraction from baseline and proposal
SIG="std::string CWallet::SendRegistrationTx(const std::string& username, std::string& strError)"
mkdir -p $T/b $T/p; git show $BASE:src/wallet.cpp > $T/wallet_base.cpp
rlt-dsc-001/harness/extract_fn.sh $T/wallet_base.cpp "$SIG" > $T/b/extracted_SendRegistrationTx.inc
rlt-dsc-001/harness/extract_fn.sh src/wallet.cpp "$SIG" > $T/p/extracted_SendRegistrationTx.inc
g++ -std=c++11 -O1 -I$T/b $P/harness/registration_driver.cpp -o $T/reg_base
g++ -std=c++11 -O1 -I$T/p $P/harness/registration_driver.cpp -o $T/reg_prop
python3 -I $P/harness/registration_diff.py $T/reg_base $T/reg_prop > $R/p1_registration_diff.txt
# P2/P4: link real objects of each build
link() { # objdir out extra-flags
  objcopy --redefine-sym main=curecoind_main "$1/init.o" "$T/init_$2.o"
  g++ -O2 -std=c++11 -Wno-deprecated-declarations -DUSE_IPV6=1 $3 -I"$(dirname "$1")" -I"$1" $P/harness/real_proposal_checks.cpp \
    $(ls "$1"/*.o | grep -v '/init.o$') "$T/init_$2.o" -o "$T/$2" \
    -lboost_system -lboost_filesystem -lboost_program_options -lboost_thread -ldb_cxx -lssl -lcrypto -lz -ldl -lpthread; }
link "$BWT/src/obj" chk_base ""
link "$ROOT/src/obj" chk_prop "-DHAVE_SUPPLYINFO"
python3 -I $P/harness/subsidy_diff.py $T/chk_base $T/chk_prop > $R/p4_subsidy_diff.txt
HOME=$T $T/chk_prop supply > $R/p2_getsupplyinfo.json
python3 -I - $R/p2_getsupplyinfo.json > $R/p2_getsupplyinfo_check.txt <<'PY'
import json, sys
d = json.load(open(sys.argv[1])); f = 0
exp = {"powsubsidybound": 26265418.5, "premine": 23226285.0, "powcutoffheight": 257322,
       "stakeratemin": 0.0475, "stakeratemax": 0.52, "registrationoutputvalue": 0.01, "moneysupply": 30000000.0}
for k, v in exp.items():
    ok = abs(d[k] - v) < 1e-9; f += not ok; print(k, d[k], "ok" if ok else "MISMATCH (expected %s)" % v)
print(f"# fails={f}")
PY
grep -h "# fails" $R/*.txt
# Lean: P1 guarantee (proposal specification) builds with the V1-V5 library
( cd rlt-dsc-002/lean && lake build 2>&1 | tail -1 && printf 'import RltDsc\n#print axioms RltDsc.P1.decode_encode_valid\n#print axioms RltDsc.P1.encodeP1_agrees\n#print axioms RltDsc.P1.encodeP1_injective\n' > $T/p1.lean && lake env lean $T/p1.lean ) > $R/p1_lean.txt
cat $R/p1_lean.txt
