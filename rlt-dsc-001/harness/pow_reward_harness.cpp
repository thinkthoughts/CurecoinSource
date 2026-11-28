// RLT-DSC-001 harness: evaluates the verbatim upstream GetProofOfWorkReward
// (src/main.cpp) at every height 0..5,000,000. Shim definitions copy the
// upstream types/constants (src/util.h:36, src/util.h:39, src/main.h:35).
#include <cstdio>
#include <cstdint>
typedef long long  int64;                                   // src/util.h:36
static const int64 COIN = 1000000;                          // src/util.h:39
static const int64 MAX_MINT_PROOF_OF_WORK = 13 * COIN;      // src/main.h:35
static const unsigned int HF_BLOCK = 257322;                // src/main.h:40
struct uint256 { uint256(int=0){} };                        // prevHash is unused by the function
#include "extracted_GetProofOfWorkReward.inc"

int main() {
    const int H = 5000000;
    int64 prev = -1; int64 sumAll = 0; int64 sumReachable = 0;
    printf("# bracket table: first_height value_units\n");
    for (int h = 0; h <= H; ++h) {
        int64 v = GetProofOfWorkReward(h, 0, uint256(0));
        if (GetProofOfWorkReward(h, 12345, uint256(0)) != v + 12345) { printf("FAIL fee additivity at %d\n", h); return 1; }
        if (v != prev) { printf("%d %lld\n", h, (long long)v); prev = v; }
        sumAll += v;
        if (h >= 1 && h <= (int)HF_BLOCK) sumReachable += v;
    }
    printf("# sum_subsidy_heights_1_to_HF_BLOCK_units %lld\n", (long long)sumReachable);
    printf("# sum_subsidy_heights_0_to_%d_units %lld\n", H, (long long)sumAll);
    return 0;
}
