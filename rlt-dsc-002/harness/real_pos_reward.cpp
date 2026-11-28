// RLT-DSC-002 differential harness: links the object files of the baseline
// build (make -f makefile.unix at a3eb106) and calls the real consensus
// functions GetProofOfStakeReward / GetProofOfWorkReward with real CBigNum.
// Input lines:  <era pre|post> <nBits hex>   ; output: <era> <nBits> <rate>
// The rate is recovered exactly by calling with nCoinAge = 12053 = 365*33+8,
// for which nSubsidy = rate * 33.
// No wallet, datadir, network or chain state is opened.
#include "main.h"
#include "util.h"
#include <cstdio>
#include <cstring>
#undef printf   // util.h redirects printf to debug.log; restore stdio for harness output
int main() {
    char era[8]; unsigned int nBits;
    while (scanf("%7s %x", era, &nBits) == 2) {
        nBestHeight = (strcmp(era, "post") == 0) ? (int)HF_BLOCK + 1000000 : 100000;
        int64 s = GetProofOfStakeReward(12053, nBits, 0);
        if (s % 33 != 0) { printf("FAIL nonmultiple %s %08x %lld\n", era, nBits, (long long)s); return 1; }
        printf("%s %08x %lld\n", era, nBits, (long long)(s / 33));
    }
    // Overflow boundary observation at the maximal post-HF rate (nBits = PoS limit).
    nBestHeight = (int)HF_BLOCK + 1000000;
    unsigned int nLimitBits = CBigNum(~uint256(0) >> 24).GetCompact();
    int64 A = 537492542940LL;
    printf("# boundary coin_age=%lld subsidy=%lld expected=%lld\n", (long long)A,
           (long long)GetProofOfStakeReward(A, nLimitBits, 0), (long long)(520000LL * A * 33 / 12053));
    printf("# beyond_boundary coin_age=%lld subsidy=%lld (signed overflow: undefined behaviour; value is this build's observation)\n",
           (long long)(A + 1), (long long)GetProofOfStakeReward(A + 1, nLimitBits, 0));
    for (int h : {1, 2, 210239, 210240, 257322}) printf("# pow_reward h=%d %lld\n", h, (long long)GetProofOfWorkReward(h, 0, 0));
    return 0;
}
