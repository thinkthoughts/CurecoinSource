# RLT-DSC-002 — Verification Refinement of V1–V5 and Engineering Proposals

| Field | Value |
| --- | --- |
| Initiative | RLT-FRO DIY research — Distributed Scientific Computing (DSC) |
| Baseline | `a3eb106715638e316eb03af383dc27aad2e89536` (equal to upstream `cygnusxi/CurecoinSource` master on 2026-11-28) |
| Builds on | `rlt-dsc-source-001` (RLT-DSC-001 assessment, preserved and re-run unchanged) |
| Research branch | `rlt-dsc-002` — this report, Lean library, real-binary evidence; upstream files byte-identical to the baseline |
| Proposals branch | `rlt-dsc-002-proposals` — `rlt-dsc-002` plus four proposal commits (P1–P4) touching `src/` and `README.md`, with differential evidence; **unmerged** |
| Companion | [`RLT-DSC-002-SUSTAINABILITY-CORRESPONDENCE.md`](RLT-DSC-002-SUSTAINABILITY-CORRESPONDENCE.md) |
| Date | 2026-11-28 |

**Summary.** All five RLT-DSC-001 candidates are now Lean 4 theorems, checked by the Lean 4.15.0 kernel using only its standard axioms (`propext`, `Quot.sound`, and in some theorems `Classical.choice`), with zero `sorry` and zero `native_decide`. Each theorem is about an explicit model. The bridge from model to the pinned C++ is a separate layer of implementation evidence: verbatim compiled extraction (RLT-DSC-001), plus — new here — a build of `curecoind` from the baseline and a three-way agreement check (real linked binary = Lean model = Python model) over 6,000 staking-rate cases. Four engineering proposals sit on a separate branch: two zero-risk (wallet input check, read-only supply RPC), one documentation-only, and one consensus-touching (overflow-free staking reward), each with differential evidence against the baseline.

---

## 1. The three layers

| Layer | Meaning | What it can establish |
| --- | --- | --- |
| **Formal guarantee** | A Lean theorem about a model, checked by the kernel | The stated conclusion follows from the stated premises for every input |
| **Implementation correspondence** | Evidence that the model matches the pinned C++ | Agreement on all compiled cases; reading of the remaining code paths |
| **External dependency** | A fact that lives outside the repository | Named, with its source; never inferred from chain validity |

## 2. V1–V5: guarantee, correspondence, dependency

### V1 — Registration encoding (`rlt-dsc-002/lean/RltDsc/V1Registration.lean`)

| Layer | Content |
| --- | --- |
| Formal | `encode_count`: 1 output for ≤ 16 bytes, else ⌈n/16⌉, always 1–4. `encode_reject`: > 64 bytes → rejected. `encode_payload_length`: every payload is 20 bytes. `decode_encode`: for every NUL-free byte string of length ≤ 64, decoding recovers it. `encode_injective`. `marker_index`, `marker_distinct`, `marker_A_distinct`: the third payload byte identifies the chunk, so output order (randomised by change insertion) can be recovered. |
| Premises | Length ≤ 64 bytes; no `0x00` byte. |
| Correspondence | Model mirrors `wallet.cpp:2351-2422` line by line (prefix bytes, `substr(i*16,16)`, NUL padding to 20). The RLT-DSC-001 harness compiles the verbatim function (SHA-256 `e27ce0cc…`) and agrees on 497 cases; the proposals differential adds 2,566. |
| External | Research Core's real decoder; whether it follows the reference decoder specified here. Unspendability of outputs rests on RIPEMD-160∘SHA-256 preimage resistance. |

### V2 — PoW schedule and reachable emission (`V2PowSchedule.lean`)

| Layer | Content |
| --- | --- |
| Formal | `table_floor_half`: each of the 23 halvings is ⌊previous/2⌋. `reward_tail`: subsidy is 1 unit for all heights ≥ 4,835,520. `reachable_pow_subsidy`: Σ subsidy over heights 1…257,322 = **26,265,418,500,000 units (26,265,418.5 CURE)** — proved by interval decomposition, without enumeration. `premine_share`: 88.42 % < premine share < 88.43 %. `issuance_bound`: if each coinbase ≤ subsidy + fees, cumulative coinbase ≤ Σ subsidy + Σ fees. |
| Premises | The integer table equals the C++ `double`-literal conversions. |
| Correspondence | Compiled verbatim function evaluated at every height 0…5,000,000 (RLT-DSC-001) and, new here, the real linked `GetProofOfWorkReward` at heights 1, 2, 210,239, 210,240 and 257,322. PoW rejection above 257,322 by reading `main.cpp:2255`. |
| External | None for the schedule; actual coinbase amounts claimed by historical miners are chain data. |

### V3 — Stake-rate bisection (`V3PosBisection.lean`)

| Layer | Content |
| --- | --- |
| Formal | `exhausts_post` / `exhausts_pre`: every branch sequence leaves the loop within 6 (post-fork) or 4 (pre-fork) steps, and `not_exhausts_*` shows those step counts are tight. `bisect_stable`: further fuel changes nothing, so the 6-step model **is** the unbounded C++ loop (`ratePost_is_loop`). `bisect_bounds`: lo₀ < result ≤ hi₀. `bisect_mono`: a weaker predicate never lowers the result — proved for arbitrary predicates. `outcomes_post_card` = 64, `outcomes_pre_card` = 16. `ratePost_range`: **4.75 % ≤ rate ≤ 52 % per coin-year for every target**. `ratePost_mono`: rate is monotone in target for every target pair. |
| Premises | P(mid) := mid⁴·T_lim > L⁴·T with T, T_lim natural numbers (CBigNum is arbitrary precision). |
| Correspondence | **Real-binary three-way check**: 3,000 compact targets × 2 eras = 6,000 cases; the real `GetProofOfStakeReward` linked from the baseline build, the Lean `bisect` evaluated by Lean, and the RLT-DSC-001 Python model agree on every case (`rlt-dsc-002/results/differential_pos.txt`). |
| External | Which targets the live chain actually used (PoS difficulty history). |

### V4 — Overflow boundary (`V4Overflow.lean`)

| Layer | Content |
| --- | --- |
| Formal | `threshold_post_exact`: 520,000 × 537,492,542,940 × 33 ≤ 2⁶³−1 < 520,000 × (537,492,542,940 + 1) × 33 (and the pre-fork analogue). `no_overflow_post`. `coinDays_le`: the coin-age computation (`GetCoinAge`, per-input floors) never exceeds Σ vᵢΔtᵢ / (COIN·86400). `no_overflow_from_inputs`: if Σ vᵢΔtᵢ < (threshold + 1)·COIN·86400 then the subsidy product fits in int64 for **every** rate the bisection can return. `example_30M_49y`. |
| Premises | The input-level value×age bound — a chain-data fact. |
| Correspondence | Real binary at the boundary returns the exact floor (765,234,550,472,944 units); one coin-day beyond, this build returns −765,234,550,472,246 — signed overflow, undefined behaviour, recorded as an observation of this compiler and flags. Because a negative bound rejects every coinstake reward, an honest stake in that region would be refused. |
| External | Circulating supply and the largest single coinstake value×age on the live chain. |

### V5 — Money-supply ledger (`V5Ledger.lean`)

| Layer | Content |
| --- | --- |
| Formal | `delta_eq_mint_sub_fees`; `supply_telescopes`: supplyₙ = s₀ + Σ (mint − fees); `delta_decomposition`: ΔSupply = coinbase + stakeReward − fees; `pos_fees_destroyed`: with an empty PoS coinbase, ΔSupply = stakeReward − fees; `pos_delta_bound`; `pow_delta_bound`: ΔSupply ≤ subsidy when the coinbase bound holds; `spendable_le`. |
| Premises | Values as integers within MoneyRange; blocks connected in sequence. |
| Correspondence | By reading `main.cpp:1676-1716`, `2184-2186`, `1503-1529`. A replay against chain data remains a next-stage obligation. |
| External | Chain history. |

## 3. Implementation-correspondence assets added in this stage

1. **Baseline node build.** `rlt-dsc-002/harness/build_baseline.sh` builds `curecoind` from the pinned commit in a separate detached worktree (verified clean and at the baseline), on Ubuntu 24.04, g++ 13.3, Boost, OpenSSL 3, BDB.
2. **Linked harness.** The test program links the build's object files (with `main` in `init.o` renamed) and calls the real consensus functions; `HOME` points to a throwaway directory, and no wallet, peer or chain database is opened.
3. **Three-way differential.** `rlt-dsc-002/harness/differential_pos.py`: real binary = Lean = Python, 6,000/6,000.

## 4. Engineering proposals (branch `rlt-dsc-002-proposals`, unmerged)

| ID | Change | Risk class | Verified | Proposed (needs maintainer decision) |
| --- | --- | --- | --- | --- |
| **P1** | `SendRegistrationTx` accepts only non-empty printable ASCII (0x20–0x7E) | Wallet policy; consensus unchanged | Lean `RltDsc.P1.decode_encode_valid` — round trip for **every** accepted input, with zero side premises; `encodeP1_agrees` — identical encoding on accepted inputs. Differential: 2,566 accepted names byte-identical to the baseline; 8 newly rejected classes (empty, NUL, control, DEL, non-ASCII) | Whether Research Core needs any non-ASCII username |
| **P2** | Read-only `getsupplyinfo` RPC: recorded supply, tip mint, PoW cut-off, PoW subsidy bound (recomputed from `GetProofOfWorkReward`), premine, stake-rate bounds, registration output value | Read-only RPC | Linked call on a synthetic tip: every field equals the Lean-proved value (`p2_getsupplyinfo_check.txt`) | Field names; whether to add burned-output count (D2) |
| **P3** | Comments state checked stake-rate caps; README states the wallet's 64-character ASCII limit | Documentation | Build and diff | Wording |
| **P4** | Staking-reward product formed in CBigNum; result identical wherever the baseline is defined, 0 where the baseline overflows | **Consensus-touching** — activate only by coordinated upgrade | Differential on real builds: 7,956 safe-region cases baseline = proposal = exact floor; 918 overflow-region cases proposal = 0 | Whether to adopt; which deterministic rule to use beyond the boundary (0 is conservative; exact bignum interest is the alternative) |

**Design notes (proposed, unimplemented).**
- **P5 height-explicit gating.** Pass the validated block's height into `GetProofOfStakeReward` and `GetCoinAge` in place of the global `nBestHeight`, and stop `GetCoinAge` from writing `nStakeMinAge`. Equivalent at current heights; removes reorg- and sync-order dependence near 257,322. Consensus-touching; needs historical replay before any adoption.
- **P6 spec-linked regression tests.** Turn the RLT harnesses into a `make check` target and a CI job, so each Lean statement has a matching executable test against the real build.
- **D1/D2, S1–S4** — distribution certificates, burned-output accounting and energy measurement; see the sustainability assessment.

## 5. What RLT-FRO can offer Joshua and the CureCoin maintainers

A compact, independently reproducible package, framed as research for their evaluation:
1. **A checked specification** of emission (V2, V3, V5) and registration (V1, P1), with every premise named.
2. **A correspondence kit** that builds their pinned source and checks the real binary against the specification — usable in their CI (P6).
3. **Four small, reviewable patches** sorted by risk, the lowest-risk two (P1, P2) independent of consensus.
4. **A transparency path** (P2, D1, D2) that lets anyone reconcile supply and science payouts with published rules.
5. **A measurement protocol** (S1–S4) for energy and carbon per unit of folding work, using ISO/IEC 21031 SCI.

## 6. Limitations and next obligations

- Lean results concern the models; correspondence for V3/V4 is now strong (real binary), for V1/V2 strong (verbatim compilation), and for V5 by reading only.
- P4 and P5 change consensus behaviour in regions that are currently unreachable (P4) or currently equivalent (P5); both need maintainer review and historical replay.
- RLT kernel versions of V2/V4 (Robinson's Q arithmetic) and a V3 64-leaf certificate remain proposed; this stage used Lean.
- **RLT-DSC-003 candidates:** read-only replay of a pinned, hashed chain snapshot (V5 telescoping, registration count for D2); P5 analysis; S1 measurement pilot; alignment with `thinkthoughts/rlt-dsc`.

## 7. Reproduction

```bash
git checkout rlt-dsc-002
rlt-dsc-002/run_all.sh            # re-runs RLT-DSC-001, builds Lean, builds baseline node, differential
git checkout rlt-dsc-002-proposals
rlt-dsc-002/proposals/run_proposals.sh   # builds proposals, baseline-vs-proposal differentials, Lean P1
```

Evidence files: `rlt-dsc-002/results/` (research) and `rlt-dsc-002/proposals/results/` (proposals branch).
