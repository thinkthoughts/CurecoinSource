// RLT-DSC-001 harness: evaluates upstream constant expressions that mix
// double literals with int64 (implicit truncation toward zero on conversion).
// Each expression is copied from the cited upstream line.
#include <cstdio>
typedef long long int64;
static const int64 COIN = 1000000;                                   // src/util.h:39
static const int64 CENT = 10000;                                     // src/util.h:40
static const int64 MIN_TX_FEE = 0.0001 * COIN;                       // src/main.h:32
static const int64 MAX_MONEY = 156000000 * COIN;                     // src/main.h:34
static const int64 MAX_MINT_PROOF_OF_WORK = 13 * COIN;               // src/main.h:35
static const int64 MAX_MINT_PROOF_OF_STAKE = 0.01 * MAX_MINT_PROOF_OF_WORK; // src/main.h:36
int main() {
    printf("COIN %lld\nCENT %lld\nMIN_TX_FEE %lld\nMAX_MONEY %lld\n", COIN, CENT, MIN_TX_FEE, MAX_MONEY);
    printf("MAX_MINT_PROOF_OF_WORK %lld\nMAX_MINT_PROOF_OF_STAKE %lld\n", MAX_MINT_PROOF_OF_WORK, MAX_MINT_PROOF_OF_STAKE);
    printf("HF_RATE_LIMIT (int64)(0.04*MAX_MINT_PROOF_OF_WORK) %lld\n", (int64)(0.04 * MAX_MINT_PROOF_OF_WORK)); // src/main.cpp:1050,1078
    printf("registration_output_units 10000 = %lld CENT = %.6f CURE\n", 10000/CENT, 10000.0/COIN);       // src/wallet.cpp:2354
    printf("YEAR_DENOMINATOR (365*33+8) %d ; days_per_year %.10f\n", 365*33+8, (365*33+8)/33.0);           // src/main.cpp:1082
    printf("MAX_MONEY_fits_int64 %d\n", MAX_MONEY > 0 && MAX_MONEY / COIN == 156000000);
    return 0;
}
