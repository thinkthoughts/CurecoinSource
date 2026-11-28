# RLT-DSC-001 — Initial Source Assessment of CurecoinSource

| Field | Value |
| --- | --- |
| Initiative | RLT-FRO DIY research — Distributed Scientific Computing (DSC) |
| Repository | https://github.com/thinkthoughts/CurecoinSource (fork of https://github.com/cygnusxi/CurecoinSource) |
| Baseline commit | `a3eb106715638e316eb03af383dc27aad2e89536` ("Add Contributor Covenant Code of Conduct", 2026-10-26) |
| Baseline tree | `fed743db72bbc8b4c63d07d098885176e85a442d` |
| Research branch | `rlt-dsc-source-001` (unmerged, for independent review) |
| Companion repository | https://github.com/thinkthoughts/rlt-dsc (developed independently by ChatGPT) |
| Assessment date | 2026-11-28 |
| Evidence directory | [`rlt-dsc-001/`](rlt-dsc-001/) — harnesses, results, reproduction script |

**Scope statement.** This is a read-only source assessment. The branch adds two new paths (this file and `rlt-dsc-001/`) and leaves every upstream file byte-identical to the baseline. The investigation involved no wallet, key, funds, network peer or blockchain transaction, and no upstream pull request. Every harness runs offline against stubs.

**Headline.** CurecoinSource is a Peercoin-lineage wallet and consensus node. The repository implements coin emission (a premine, a proof-of-work subsidy that ends at block 257,322, then proof-of-stake interest), and a wallet-side *encoder* for Research Core username registrations. Scientific computation (Folding@home), contribution accounting (points per username), and the reward payouts for science are all performed by external systems. The chain records payout transactions as ordinary transfers. Chain validity therefore certifies the arithmetic of transfers and emission; the scientific link between a work unit and a reward rests entirely on external trust.

---

## 1. Source identity and reproducible baseline

| Check | Result | Evidence class |
| --- | --- | --- |
| `git rev-parse HEAD` of fresh clone of the fork | `a3eb1067…6e89536` | Source identity (local) |
| Object type of pinned hash | `commit`; tree `fed743db…5a442d`; 390 tracked files; 349 commits in history | Source identity (local) |
| SHA-256 of `git ls-tree -r` listing (`objectname path`) | `0bc90bd7b2c518984b616d51d5ecebdb87bd68a13777a9ccc914c5932146aa4a` | Source identity (local) |
| Per-file SHA-256 of ten key files | [`results/baseline_manifest.txt`](rlt-dsc-001/results/baseline_manifest.txt) | Source identity (local) |
| Upstream `cygnusxi/CurecoinSource` `refs/heads/master` and `HEAD` at query time | equal to the baseline (`git ls-remote`, 2026-11-28); upstream `dev` is at `44e25e0` and is outside scope | Externally supplied observation |
| Upstream files changed on the research branch | 0 (checked by `run_all.sh` with `git diff --name-only` against the baseline) | Source identity (local) |

Repository notes relevant to reproducibility: `build_cmake/` (a configured CMake cache) and `src/obj/emptyfile` are tracked build artefacts; the baseline was assessed by source reading and targeted extraction, with a full node build deferred (see §8).

## 2. Architecture map

The codebase is Bitcoin 0.8-era / Peercoin (PPCoin) C++ with a Qt GUI. Units: `COIN = 1,000,000` base units (6 decimals, `src/util.h:39`), `CENT = 10,000`.

| Layer | Files | Role in the DSC question |
| --- | --- | --- |
| **Wallet** | `wallet.cpp/.h`, `walletdb.*`, `keystore.*`, `crypter.*`, `key.*`, `rpcwallet.cpp`, `rpcdump.cpp`, `qt/*` | Key management, coin selection, transaction creation, staking (`CreateCoinStake`), and the **registration encoder** `CWallet::SendRegistrationTx` (`wallet.cpp:2351-2422`), invoked from the Qt menu *Research → Register for Research…* (`qt/curecoingui.cpp:1177-1229`). |
| **Consensus** | `main.cpp/.h`, `kernel.cpp/.h`, `script.*`, `bignum.h`, `checkpoints.*` | Transaction and block validity, emission (`GetProofOfWorkReward` `main.cpp:958-1039`, `GetProofOfStakeReward` `main.cpp:1042-1088`), coin age (`main.cpp:2005-2043`), stake kernel (`kernel.cpp`), money-supply ledger (`main.cpp:1713-1714`), PoW cut-off (`main.cpp:2255-2256`), hardened and synchronized checkpoints. |
| **Network / governance** | `net.*`, `protocol.*`, `addrman.*`, `alert.*`, `checkpoints.cpp` (sync checkpoint master key, line 378) | Peer transport; signed alerts and signed synchronized checkpoints (centralized keys). |
| **Scientific computation** | — | Performed by the external Folding@home client. The repository contains UI text and README instructions only. |
| **Contribution accounting** | — | Performed externally: Folding@home stats (team `224497`) and the Curecoin Research Core service. The repository contains the username *encoder*; the *decoder* and points ledger live elsewhere. |
| **Reward distribution** | Consensus emission: in source. Science payouts: external. | Emission rules are consensus code. README step 5 ("expect your CureCoins within 24-32 hours") describes payouts performed by an external operator as ordinary transactions. |

### 2.1 Correspondence chain

```
F@H work unit ──(F@H servers validate, assign points)──▶ F@H stats (username, team 224497)
      external                                                   external
                                                                     │
Wallet ──SendRegistrationTx──▶ on-chain outputs "CFA:<name>" / "CF1:…CF4:"   (in source: encoder)
                                                                     │
                       Research Core: decode markers, map username→address,
                       convert points→CURE, choose payout amounts                (external)
                                                                     │
                       Payout wallet ──ordinary tx──▶ contributor address        (chain validates
                                                                                  only the transfer)
```

Each arrow labelled *external* is a trust dependency listed in §3.

## 3. Implemented in source vs. external dependency

| Operation | Location | Status |
| --- | --- | --- |
| Emission schedule (premine, PoW halvings, PoS interest) | `main.cpp:958-1088` | Implemented, consensus-enforced |
| PoW termination at height > 257,322 | `main.cpp:2255`, `HF_BLOCK` `main.h:40` | Implemented, consensus-enforced |
| Fee destruction and money-supply ledger | `main.cpp:1676-1716`, `CheckBlock` `main.cpp:2185` | Implemented |
| Research username → on-chain marker encoding | `wallet.cpp:2351-2422` | Implemented (wallet policy; consensus treats outputs as ordinary P2PKH) |
| Marker decoding, uniqueness, address binding | — | External (Research Core) |
| Folding@home computation and work-unit validation | — | External (Folding@home) |
| Points per username, team membership | — | External (F@H stats; README also cites extremeoverclocking.com) |
| Points → CURE conversion and payout schedule | — | External (Research Core operator); the funding source of payouts is undocumented in the repository |
| Purpose of the 23,226,285 CURE height-1 premine | `main.cpp:962-963` (amount only) | Amount in source; purpose external/undocumented |
| Chain-history trust shortcuts | `checkpoints.cpp:25-38` (hardened checkpoints to height 1,170,000); `init.cpp:703-706` (default `assumevalid` = checkpoint 1,170,000, skipping standard script/signature checks for ancestors, `main.cpp:1630-1641`) | Implemented; introduces trust in the checkpoint authors |
| Synchronized checkpoints and alerts | `checkpoints.cpp:378` master public key; `alert.cpp:20-21` alert public keys | Implemented; trust in key holders |
| Peer discovery | `SeedNode.md`, `addnode` guidance, explorer `chainz.cryptoid.info` | External |

**Explicit external trust dependencies (T1–T7).** T1 Folding@home validates work units and assigns points. T2 the stats source reports points per username faithfully. T3 Research Core decodes registration markers as the encoder intends (§5 V1 states the specification it must meet). T4 Research Core applies a points→CURE rule; that rule is absent from the repository. T5 the payout operator funds and sends payouts. T6 checkpoint and `assumevalid` authors selected honest blocks. T7 the sync-checkpoint and alert key holders act honestly.

## 4. Invariants identified

Exact integer arithmetic dominates the consensus code; three places mix `double` literals with `int64` and rely on truncation (checked in §6).

1. **Unit constants** (`util.h:39-40`, `main.h:32-37`): `MIN_TX_FEE = MIN_TXOUT_AMOUNT = 100`, `MAX_MONEY = 156·10¹⁴`, `MAX_MINT_PROOF_OF_STAKE = 130,000`, post-HF rate limit `(int64)(0.04·13·COIN) = 520,000`.
2. **PoW subsidy schedule**: 26 constant brackets on 210,240-block intervals, each halving step equal to `⌊previous/2⌋`, terminal tail value 1 unit; fee additivity `reward(h, f) = reward(h, 0) + f`.
3. **Reachable PoW emission**: since PoW blocks above `HF_BLOCK` are rejected, only three bracket values ever apply on mainnet.
4. **PoS rate bisection**: termination, bounds, finite output set, monotonicity in target.
5. **PoS subsidy arithmetic**: `rate·coinAge·33 / 12053` (12053/33 = 365.2424… days) and its signed-64-bit overflow boundary.
6. **Coin age** (`main.cpp:2005-2043`): cent-seconds floored per input, then coin-days; minimum age 4 days post-HF; the reward path uses uncapped age (the 90-day cap at `kernel.cpp:303` applies to kernel weight only).
7. **Money-supply ledger** (`main.cpp:1713-1714`): `supplyₙ = supplyₙ₋₁ + ValueOut − ValueIn`, `nMint = ΔSupply + nFees`; PoS coinbase is empty (`main.cpp:2185`), so fees in PoS blocks are destroyed.
8. **Coinstake bound** (`main.cpp:1510`): `stakeReward ≤ PoSReward(coinAge) − GetMinFee() + MIN_TX_FEE`.
9. **Registration encoding**: fixed 20-byte payloads, 1–4 outputs, 10,000 units each, prefix-indexed chunks.
10. **Difficulty retarget clamp** (`main.cpp:1156-1184`): bounded spacing ratio; recorded here, deferred to a later stage.
11. **Checkpoint map**: strictly increasing heights; `assumevalid` hash equals the last hardened checkpoint.

## 5. Verification candidates (five selected)

Each candidate lists exact source, premises, the expected conclusion, and the evidence gathered in this stage.

### V1 — Registration encoding is well-formed and decodable
- **Source**: `CWallet::SendRegistrationTx`, `src/wallet.cpp:2351-2422`; push serialization `src/script.h:530-555`; change-output random insertion `src/wallet.cpp:1400`.
- **Premises**: `u` is a byte string with `|u| ≤ 64` (`std::string::length()` counts bytes); `u` contains no `0x00` byte.
- **Conclusions**: (a) output count `k = 1` for `|u| ≤ 16`, else `k = ⌈|u|/16⌉ ∈ {2,3,4}`; (b) each payload is exactly 20 bytes (`"CFA:"`/`"CFi:"` + ≤16 data bytes + NUL padding) inside the 25-byte P2PKH template; (c) each output carries 10,000 units (0.01 CURE = 1 CENT), total `10,000·k`; (d) `decode(encode(u)) = u`, hence `encode` is injective on NUL-free strings; (e) because every chunk carries its index, decoding is independent of output order, which matters because the change output is inserted at a random position.
- **Boundary facts**: `|u| = 16` uses the single `CFA:` form, `|u| = 17` uses `CF1:`+`CF2:`; `|u| > 64` is rejected with the message "max 64 characters"; the function itself accepts the empty string (the GUI blocks it).
- **Evidence (bounded computation + source correspondence)**: the function body is extracted verbatim by signature (SHA-256 `e27ce0cc…92ad`) and compiled against stub wallet classes that capture `vecSend`. 497 cases (lengths 0–70 × 7 alphabets) pass (a)–(d), and every multi-output case also decodes correctly with its outputs in reversed order (e). Results: [`results/registration.txt`](rlt-dsc-001/results/registration.txt).
- **Observations outside the premises**: a trailing NUL is lost in decoding; a 2-byte UTF-8 character straddling byte 16 is split across chunks (decoders must concatenate bytes before UTF-8 decoding); the 64-limit is in bytes, so a 40-character non-ASCII name (80 bytes) is rejected; README states a 50-character limit for the Research Core username, while code and CHANGELOG state 64.
- **Further assumption**: the outputs are unspendable under preimage resistance of RIPEMD-160∘SHA-256 (a cryptographic assumption, outside proof scope). Burned registration value remains inside `nMoneySupply`.

### V2 — PoW subsidy table and reachable PoW emission
- **Source**: `GetProofOfWorkReward`, `src/main.cpp:958-1039`; PoW rejection `src/main.cpp:2255-2256`; coinbase bound `src/main.cpp:1738`.
- **Premises**: IEEE-754 binary64 for `double`, truncating conversion to `int64`; mainnet `HF_BLOCK = 257322`.
- **Conclusions**: (a) every `double`-literal bracket converts to the intended integer (table below); (b) from height 2 onward each step equals `⌊previous/2⌋`; (c) the subsidy function is constant at 1 unit for all `h ≥ 4,835,520`; (d) total PoW subsidy over heights 1…257,322 is **26,265,418,500,000 units = 26,265,418.5 CURE**, closed form `23,226,285·10⁶ + 210,238·13·10⁶ + 47,083·6.5·10⁶`; the premine is 88.43 % of it; (e) all 22 halving boundaries above 257,322 are unreachable on mainnet. Coinbase value is bounded *above* by subsidy + fees, so (d) is an upper bound on PoW-created coins (genesis excluded).
- **Evidence (bounded computation + source correspondence)**: verbatim extraction (SHA-256 `51137fb9…1157`) compiled with g++ 13.3 and evaluated at every height 0…5,000,000, which covers every branch of the function. Closed form recomputed independently in Python. Results: [`results/pow_reward.txt`](rlt-dsc-001/results/pow_reward.txt), [`results/emission.txt`](rlt-dsc-001/results/emission.txt).

| From height | Units | | From height | Units |
| --- | --- | --- | --- | --- |
| 1 (premine) | 23,226,285,000,000 | | 1,471,680 | 101,562 |
| 2 | 13,000,000 | | 2,102,400 | 12,695 |
| 210,240 | 6,500,000 | | 3,153,600 | 396 |
| 420,480 (unreachable) | 3,250,000 | | 4,835,520 | 1 |

### V3 — PoS interest-rate bisection
- **Source**: `GetProofOfStakeReward`, `src/main.cpp:1042-1088`; `bnProofOfStakeLimit = ~0 >> 24`, `src/main.cpp:48`.
- **Premises**: `L = 130,000, lo₀ = 10,000` (pre-HF) or `L = 520,000, lo₀ = 40,000` (post-HF); step `CENT = 10,000`; `T_lim = SetCompact(GetCompact(bnProofOfStakeLimit))`; target `T > 0`.
- **Conclusions**: (a) the loop terminates after exactly 4 (pre-HF) or 6 (post-HF) iterations; (b) the result satisfies `lo₀ < r ≤ L`, strictly above the lower bound because the function returns the *upper* end; (c) the reachable set is exactly 16 / 64 values, minimum 17,500 / 47,500, maximum 130,000 / 520,000; (d) `r` is non-decreasing in `T`.
- **Interpretation**: rate is in base units per coin-year, so post-HF the consensus rate ranges from **4.75 % to 52 % per coin-year** depending on PoS difficulty (pre-HF 1.75 %–13 %). The inline comments describe these lines as "4% hardfork" and "1% annual interest"; the comments match the configured *lower* bounds, and the reachable rates sit above them. Which part of the range the live chain occupied is an external observation.
- **Evidence**: (a)–(c) exhaustive enumeration of the bisection decision tree (every branch combination), which covers every possible target; (d) sampled over 173 compact targets. The model is an exact-integer Python re-implementation (CBigNum is arbitrary precision); correspondence to C++ is by source reading. Results: [`results/pos_reward.txt`](rlt-dsc-001/results/pos_reward.txt).

### V4 — PoS subsidy overflow boundary
- **Source**: `src/main.cpp:1082` (`nRewardCoinYear * nCoinAge * 33 / (365 * 33 + 8)`, signed `int64`); coin age `src/main.cpp:2005-2043`.
- **Premise (stated, external)**: the coinstake's total coin-age `A` (coin-days) satisfies `A ≤ 537,492,542,940` post-HF (`⌊(2⁶³−1)/(520,000·33)⌋`), or `A ≤ 2,149,970,171,761` pre-HF.
- **Conclusion**: under the premise the product stays in signed 64-bit range and the subsidy equals the exact rational floor `⌊r·A·33/12053⌋`; the boundary is tight (`A+1` overflows at the maximum rate).
- **Why the premise is needed**: the type-level bound (one input of `MAX_MONEY`, Δt < 2³² s) gives 7.75·10¹² coin-days, above the threshold, and the reward path has no age cap. Equivalently, safety holds when `coins × days ≤ 5.37·10¹¹`, e.g. any stake below 30 million coins aged under 49 years. The circulating supply bound needed to discharge the premise is chain data (external).
- **Evidence**: exact integer computation with a tightness check. Results: [`results/pos_reward.txt`](rlt-dsc-001/results/pos_reward.txt).

### V5 — Money-supply ledger identity and fee destruction
- **Source**: `ConnectBlock`, `src/main.cpp:1676-1716` (ledger lines 1713-1714); `CheckBlock` `src/main.cpp:2184-2186`; `ConnectInputs` `src/main.cpp:1503-1529`.
- **Premises**: blocks connect sequentially; every non-coinbase, non-coinstake transaction satisfies `ValueIn ≥ ValueOut` (enforced at `main.cpp:1515`).
- **Conclusions**: (a) `nMint = ΔSupply + nFees` per block; (b) telescoping, `supplyₙ = Σᵢ≤ₙ (nMintᵢ − nFeesᵢ)`; (c) in PoS blocks the coinbase is a single empty output, so `ΔSupply = stakeReward − nFees` and fees are destroyed; in PoW blocks the coinbase may reclaim fees (`reward + nFees`); (d) `nMoneySupply` includes burned registration outputs, so spendable supply is at most `nMoneySupply − 10,000 · (registration outputs)`.
- **Evidence**: source correspondence only in this stage. Replay against chain data is a next-stage obligation.

## 6. Computational checks performed

All checks are offline and deterministic. Reproduce from the repository root with `rlt-dsc-001/run_all.sh` (requires g++ with C++11 and Python 3).

| Check | Method | Outcome |
| --- | --- | --- |
| Baseline identity and zero upstream changes | git plumbing | pass |
| Constant expressions with `double` literals | compiled copies of `main.h:32-36`, `main.cpp:1050,1078` | all equal intended integers ([`constants.txt`](rlt-dsc-001/results/constants.txt)) |
| PoW subsidy, heights 0–5,000,000 | compiled verbatim extraction | 26 brackets, floor-half chain, fee additivity, closed-form total match |
| Registration encoder, 497 inputs | compiled verbatim extraction + reference decoder, original and reversed output order | 0 failures; 3 boundary observations |
| PoS bisection | exact-integer model, full decision tree + 173 targets | bounds, termination, monotonicity hold |
| PoS overflow boundary | exact integers | threshold and tightness confirmed |

## 7. Evidence classification

| Class | Meaning here | Items |
| --- | --- | --- |
| **Mathematical proof (checked)** | A proof checked by RLT's kernel or Lean | None in this stage. V1–V5 are stated as proof obligations in §8. |
| **Bounded computational evidence** | Deterministic finite checks on compiled or modelled code | V1 (497 cases), V2 (all heights to 5·10⁶, covering every branch), V3 (full decision tree; monotonicity sampled), V4 (threshold arithmetic), constants |
| **Source correspondence** | Agreement between checked artefact and pinned source | Verbatim extraction by signature with SHA-256 (V1, V2); re-implementation by reading (V3, V4); reading only (V5); stub shims documented in each harness header |
| **Externally supplied observations** | Claims from outside the pinned source | Upstream master equality at query time; README payout timing and 50-character limit; F@H team 224497; Research Core behaviour; premine purpose; live PoS difficulty and supply |

## 8. Limitations, unresolved dependencies and next-stage obligations

**Limitations of this stage.**
- A full node/Qt build was deferred; harnesses compile only the extracted functions with documented stubs (`CScript` push encoding reproduced for pushes below `OP_PUSHDATA1`; wallet creation/commit replaced by capture).
- V3 monotonicity is sampled; V3–V4 correspondence to C++ rests on reading the CBigNum/int64 expressions.
- Chain data, Research Core and F@H behaviour were deliberately left untouched.

**State-dependent consensus parameters (requires analysis).** `GetProofOfStakeReward` (`main.cpp:1050,1065,1078`) and `GetCoinAge` (`main.cpp:2027`) gate on the *global* tip height `nBestHeight` rather than the height of the block being validated, and `GetCoinAge` writes the global `nStakeMinAge`. `Reorganize` (`main.cpp:1761-1832`) connects blocks before `nBestHeight` advances. At current mainnet heights both sides of every comparison exceed `HF_BLOCK`, so the gates resolve identically; histories that cross height 257,322 (initial sync, deep reorganisation near the fork) need a dedicated determinism analysis.

**Repository hygiene note.** `src/alert.cpp:23-24` contains a commented testnet alert private key, a pattern inherited from the Peercoin lineage. It is recorded here for completeness; testnet governance lies outside this assessment.

**Next-stage obligations (proposed RLT-DSC-002).**
1. **Lean 4** — V1 as a theorem over `List UInt8`: `decode (encode u) = some u` for NUL-free `u` with `u.length ≤ 64`, plus the chunk-count and 20-byte lemmas.
2. **RLT kernel (Robinson's Q arithmetic)** — V2 floor-half chain and closed-form total, and V4 threshold inequality, as natural-number theorems; V3 decision tree as a 64-leaf finite certificate checked by RLT.
3. **Lean 4** — V3 generic bisection lemma: for a monotone predicate on ℕ, the loop terminates, returns a value in `(lo₀, L]`, and is monotone in the predicate parameter.
4. **Ledger model** — V5 as a fold over blocks with a telescoping theorem; then a read-only replay against a pinned, hashed chain snapshot to compare `nMoneySupply` and count on-chain registration markers.
5. **Correspondence obligations** — request (or locate) the Research Core decoder and points→CURE rule, and check them against the V1 specification; identify the payout funding source and its relation to the premine.
6. **Build reproduction** — pinned container build of `curecoind` at the baseline to compile harnesses against the real headers.
7. **Companion alignment** — map V1–V5 onto the structure of `thinkthoughts/rlt-dsc` once its baseline is pinned.

## 9. Reproduction

```bash
git clone https://github.com/thinkthoughts/CurecoinSource
cd CurecoinSource
git checkout rlt-dsc-source-001
rlt-dsc-001/run_all.sh          # regenerates rlt-dsc-001/results/*.txt
git diff --stat                 # expect no changes when results reproduce exactly
```

Files in `rlt-dsc-001/`:
- `run_all.sh` — reproduction driver (baseline manifest, extraction, compilation, checks)
- `harness/extract_fn.sh` — verbatim function extraction by signature
- `harness/pow_reward_harness.cpp`, `harness/registration_harness.cpp`, `harness/constants_harness.cpp`
- `harness/pos_checks.py`, `harness/emission_checks.py`
- `results/` — committed outputs of the run recorded in this assessment
