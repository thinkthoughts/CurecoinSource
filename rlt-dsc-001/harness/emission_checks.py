#!/usr/bin/env python3
"""RLT-DSC-001: checks on the bracket table produced by pow_reward_harness
(compiled verbatim upstream GetProofOfWorkReward)."""
import sys
COIN = 1_000_000; HF_BLOCK = 257322; INTERVAL = 210240
rows, sums = [], {}
for line in open(sys.argv[1]):
    if line.startswith("# sum_"):
        k, v = line[2:].split(); sums[k] = int(v)
    elif line[0].isdigit():
        h, v = map(int, line.split()); rows.append((h, v))
fails = []
assert rows[0] == (0, 13 * COIN) and rows[1] == (1, 23226285 * COIN) and rows[2] == (2, 13 * COIN)
halving = rows[2:]
for (h0, v0), (h1, v1) in zip(halving, halving[1:]):
    if h1 % INTERVAL: fails.append(f"boundary {h1} not multiple of {INTERVAL}")
    if v1 != v0 // 2: fails.append(f"at {h1}: {v1} != floor({v0}/2)={v0//2}")
print(f"brackets={len(rows)} halving_steps={len(halving)-1} final_value_units={rows[-1][1]} from_height={rows[-1][0]}")
print("every step equals floor(previous/2):", not fails)
expected = 23226285 * COIN + (INTERVAL - 2) * 13 * COIN + (HF_BLOCK - INTERVAL + 1) * 13 * COIN // 2
print(f"reachable_pow_subsidy_heights_1..{HF_BLOCK}_units {sums['sum_subsidy_heights_1_to_HF_BLOCK_units']}")
print(f"closed_form_units {expected}  match={expected == sums['sum_subsidy_heights_1_to_HF_BLOCK_units']}")
print(f"reachable_pow_subsidy_CURE {expected / COIN:.6f}  premine_share={23226285*COIN/expected:.4%}")
print(f"halving_heights_beyond_HF_BLOCK_unreachable_on_mainnet {sum(1 for h,_ in rows if h > HF_BLOCK)}")
for f in fails: print("FAIL", f)
print(f"# fails={len(fails)}")
sys.exit(1 if fails else 0)
