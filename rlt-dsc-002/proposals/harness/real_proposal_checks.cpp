// RLT-DSC-002 proposals: linked against object files of either the baseline or
// the proposals build. Mode "subsidy": prints GetProofOfStakeReward for
// (era, nBits, coinAge) triples. Mode "supply": calls the P2 RPC on a
// synthetic tip index (proposals build only; no chain, wallet or network).
#include "main.h"
#include "util.h"
#include "curecoinrpc.h"
#include "json/json_spirit_writer_template.h"
#include <cstdio>
#include <cstring>
#undef printf
int main(int argc, char** argv) {
    if (argc > 1 && strcmp(argv[1], "supply") == 0) {
#ifdef HAVE_SUPPLYINFO
        CBlockIndex idx; idx.nHeight = 1234567; idx.nMoneySupply = 30000000LL * COIN; idx.nMint = 123456;
        pindexBest = &idx; nBestHeight = idx.nHeight;
        json_spirit::Value v = getsupplyinfo(json_spirit::Array(), false);
        printf("%s\n", json_spirit::write_string(v, false).c_str());
#endif
        return 0;
    }
    char era[8]; unsigned int nBits; long long age;
    while (scanf("%7s %x %lld", era, &nBits, &age) == 3) {
        nBestHeight = (strcmp(era, "post") == 0) ? (int)HF_BLOCK + 1000000 : 100000;
        printf("%s %08x %lld %lld\n", era, nBits, age, (long long)GetProofOfStakeReward(age, nBits, 0));
    }
    return 0;
}
