#!/usr/bin/env bash
# Build curecoind from the pinned baseline in a separate git worktree (upstream
# files untouched) and link the RLT-DSC-002 differential harness against its
# objects. Requires: libboost-all-dev libssl-dev libdb++-dev (Ubuntu 24.04 used).
set -euo pipefail
ROOT=$(git rev-parse --show-toplevel)
BASE=a3eb106715638e316eb03af383dc27aad2e89536
WT=${BASELINE_WORKTREE:-$ROOT/../build-baseline}
[ -d "$WT" ] || git -C "$ROOT" worktree add -q --detach "$WT" "$BASE"
[ "$(git -C "$WT" rev-parse HEAD)" = "$BASE" ] || { echo "worktree not at baseline" >&2; exit 2; }
[ -z "$(git -C "$WT" status --porcelain --untracked-files=no)" ] || { echo "worktree modified" >&2; exit 3; }
make -C "$WT/src" -f makefile.unix -j"$(nproc)" USE_UPNP=- curecoind > "${TMPDIR:-/tmp}/rlt-dsc-002-build.log" 2>&1
O="$WT/src/obj"; B=$(mktemp -d)
objcopy --redefine-sym main=curecoind_main "$O/init.o" "$B/init_nomain.o"
OBJS=$(ls "$O"/*.o | grep -v '/init.o$')
g++ -O2 -std=c++11 -Wno-deprecated-declarations -DUSE_IPV6=1 -I"$WT/src" -I"$O" "$ROOT/rlt-dsc-002/harness/real_pos_reward.cpp" \
    $OBJS "$B/init_nomain.o" -o "$B/real_pos_reward" \
    -lboost_system -lboost_filesystem -lboost_program_options -lboost_thread -ldb_cxx -lssl -lcrypto -lz -ldl -lpthread
echo "$B/real_pos_reward"
