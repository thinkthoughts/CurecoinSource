#!/usr/bin/env python3
"""RLT-DSC-001 exact-integer model of GetProofOfStakeReward (src/main.cpp:1042-1088).

CBigNum is arbitrary precision, so Python int reproduces its +,*,/ (operands here are
non-negative, so C++ truncating division == Python floor division). SetCompact /
GetCompact follow src/bignum.h. This is a re-implementation checked by reading the
source (source correspondence), not a compiled extraction.
"""
import sys

COIN, CENT = 1_000_000, 10_000
MAX_MINT_POW = 13 * COIN
INT64_MAX = 2**63 - 1

def set_compact(n):
    size = n >> 24
    word = n & 0x007FFFFF
    v = word >> (8 * (3 - size)) if size <= 3 else word << (8 * (size - 3))
    return -v if (n & 0x00800000) else v

def get_compact(v):
    size = (v.bit_length() + 7) // 8
    c = (v >> (8 * (size - 3))) if size >= 3 else (v << (8 * (3 - size)))
    if c & 0x00800000:
        c >>= 8; size += 1
    return (size << 24) | (c & 0x007FFFFF)

POS_LIMIT = (2**256 - 1) >> 24                 # src/main.cpp:48
TARGET_LIMIT = set_compact(get_compact(POS_LIMIT))  # src/main.cpp:1053-1054

def reward_rate(target, post_hf):
    limit = int(0.04 * MAX_MINT_POW) if post_hf else int(0.01 * MAX_MINT_POW)
    lo, hi = (4 * CENT if post_hf else 1 * CENT), limit
    lo0, iters = lo, 0
    while lo + CENT <= hi:
        mid = (lo + hi) // 2
        if mid**4 * TARGET_LIMIT > limit**4 * target:
            hi = mid
        else:
            lo = mid
        iters += 1
    r = min(hi, limit)
    return r, lo, hi, lo0, limit, iters

def subsidy(rate, coin_age):  # src/main.cpp:1082, exact integer
    return rate * coin_age * 33 // (365 * 33 + 8)

def main():
    fails = 0
    out = []
    targets = []
    for size in range(1, 33):
        for mant in (0x000001, 0x0000FF, 0x00FFFF, 0x123456, 0x7FFFFF, 0x400000):
            t = set_compact((size << 24) | mant)
            if 0 < t <= TARGET_LIMIT:
                targets.append(t)
    targets.append(TARGET_LIMIT)
    targets = sorted(set(targets))
    for post in (False, True):
        prev = None; maxit = 0
        for t in targets:
            r, lo, hi, lo0, limit, it = reward_rate(t, post)
            maxit = max(maxit, it)
            if not (lo0 <= r <= limit): fails += 1; out.append(f"FAIL bounds post={post} t={t}")
            if not (hi - lo < CENT): fails += 1; out.append(f"FAIL resolution post={post}")
            if prev is not None and r < prev: fails += 1; out.append(f"FAIL monotone post={post} t={t}")
            prev = r
        r_easy = reward_rate(TARGET_LIMIT, post)[0]
        r_hard = reward_rate(targets[0], post)[0]
        out.append(f"post_hf={post} targets={len(targets)} max_iterations={maxit} "
                   f"rate_at_target_limit={r_easy} ({r_easy/COIN:.2%}/coin-year) "
                   f"rate_at_hardest_sampled={r_hard} ({r_hard/COIN:.2%}/coin-year)")
    # Exhaustive enumeration of the bisection decision tree: every reachable output for
    # ANY target, independent of target sampling (each step only chooses a branch).
    for post in (False, True):
        limit = int(0.04 * MAX_MINT_POW) if post else int(0.01 * MAX_MINT_POW)
        lo0 = 4 * CENT if post else 1 * CENT
        outs, stack = set(), [(lo0, limit, 0)]
        depth = 0
        while stack:
            lo, hi, d = stack.pop(); depth = max(depth, d)
            if lo + CENT <= hi:
                mid = (lo + hi) // 2
                stack += [(lo, mid, d + 1), (mid, hi, d + 1)]
            else:
                outs.add(min(hi, limit))
        outs = sorted(outs)
        if not all(lo0 < r <= limit for r in outs): fails += 1; out.append(f"FAIL strict lower bound post={post}")
        out.append(f"decision_tree post_hf={post} depth={depth} reachable_rates={len(outs)} "
                   f"min={outs[0]} ({outs[0]/COIN:.2%}) max={outs[-1]} ({outs[-1]/COIN:.2%})")
    # Overflow threshold for nRewardCoinYear * nCoinAge * 33 in signed int64
    for name, rate in (("pre_hf_max", int(0.01 * MAX_MINT_POW)), ("post_hf_max", int(0.04 * MAX_MINT_POW))):
        thr = INT64_MAX // (rate * 33)
        assert rate * thr * 33 <= INT64_MAX < rate * (thr + 1) * 33
        out.append(f"overflow_free_iff_coin_age_le {name} rate={rate} max_coin_days={thr} "
                   f"(= {thr/(156_000_000):.1f} days at MAX_MONEY/COIN coins)")
    # Coin-age upper bound reachable from types: value <= MAX_MONEY, dt < 2^32 s
    max_coin_days = (156_000_000 * COIN * (2**32 - 1) // CENT) * CENT // COIN // 86400
    out.append(f"type_level_coin_age_bound_single_input {max_coin_days} coin-days (exceeds threshold: "
               f"{max_coin_days > INT64_MAX // (520000*33)})")
    out.append(f"example subsidy rate=40000 coin_age=365243 -> {subsidy(40000, 365243)} units")
    out.append(f"# fails={fails}")
    print("\n".join(out))
    return 1 if fails else 0

if __name__ == "__main__":
    sys.exit(main())
