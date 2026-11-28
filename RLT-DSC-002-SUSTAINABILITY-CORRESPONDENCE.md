# RLT-DSC-002 — Sustainability Correspondence Assessment: Clean Money and Clean Datacenters

| Field | Value |
| --- | --- |
| Initiative | RLT-FRO DIY research — Distributed Scientific Computing (DSC) |
| Branch | `rlt-dsc-002` (research, unmerged); proposals on `rlt-dsc-002-proposals` (unmerged) |
| Baseline | `a3eb106715638e316eb03af383dc27aad2e89536` |
| Companion | [`RLT-DSC-002-VERIFICATION-REFINEMENT.md`](RLT-DSC-002-VERIFICATION-REFINEMENT.md) |
| Date | 2026-11-28 |

**Purpose.** Public descriptions of Curecoin attach sustainability meaning to it: computation that serves science in place of hash mining, an efficient proof-of-stake chain, rewards that follow scientific work. This assessment checks each such claim against three things: the pinned source, the RLT-DSC-002 Lean results, and named external observations. It then sets out a small set of tractable engineering steps. Economic redesign lies outside the scope.

**Working definitions used here.**
- *Clean money system*: issuance rules that are public, machine-checked and reconcilable with chain state; a distribution process whose inputs, rule and outputs can be audited end to end; and an energy and emissions account attached to the issuance.
- *Clean datacenter* (for DSC): computation whose energy is measured per functional unit, whose electricity is matched with carbon-free supply at the time and place it is used, and whose embodied hardware emissions are counted — the three terms of the Software Carbon Intensity (SCI) method, ISO/IEC 21031:2024 (`SCI = (E × I + M) per R`).

---

## 1. Where the energy and the money actually flow

| Flow | Location | What determines it | Evidence class |
| --- | --- | --- | --- |
| Consensus energy (block production) | `curecoind` nodes; PoS only above height 257,322 (`main.cpp:2255`) | Node count × node power; staking is a lottery over coin age, with negligible computational work | Source correspondence (PoW cut-off); node count and power are external |
| Scientific compute energy | Folding@home clients on contributors' hardware and datacenters | Hardware, utilisation, local grid | External (Folding@home) |
| Consensus issuance | Premine at height 1, PoW subsidy to 257,322, PoS interest | `GetProofOfWorkReward`, `GetProofOfStakeReward` | **Proved in Lean** (V2, V3, V5) under stated premises; correspondence by compiled extraction and a 6,000-case real-binary check |
| Science rewards | Payout wallet operated by the distribution oracle | Points → CURE rule held by the operator | External; absent from the repository |

The central structural fact: the sustainability-relevant energy (folding) and the science-relevant money (payouts) both sit outside the consensus code. The chain's own contribution is a small and now well-characterised issuance and a PoS node network.

## 2. Claim-by-claim correspondence

| Public claim | Source | What the code and proofs establish | Status |
| --- | --- | --- | --- |
| The network transitioned to pure proof-of-stake | CoinMarketCap / Crypto.com project descriptions | AcceptBlock rejects PoW blocks above 257,322; Lean V2 proves the total reachable PoW subsidy is 26,265,418.5 CURE | **Consistent; source-confirmed** |
| PoS rewards average about 10 % annually | CoinMarketCap project description | Lean V3: for every target the post-fork rate lies in [4.75 %, 52 %] per coin-year and is monotone in target | **Consistent with the proven range**; the actual average depends on live PoS difficulty (external) |
| The blockchain itself is "99 % efficient" | Developer interview, Bitcourier, 2022 | PoS consensus with negligible hashing work; a Curecoin-specific energy measurement is absent from public sources reviewed | **Plausible by mechanism; unmeasured** |
| Curecoin replaces ASIC mining with protein folding | CoinMarketCap description | Consensus mining ended at 257,322; folding is rewarded off-chain | **Accurate as a description of incentives**; folding energy is real and external, so the benefit is scientific usefulness of the energy, a separate quantity from energy saved |
| Distributions come from an automated oracle, premine held in cold storage | CoinMarketCap description | Premine amount (23,226,285 CURE) is in source and proven in V2; oracle rule and wallet are external | **Amount verified; process external** |
| Circulating supply 24,070,764 CURE | Blockspot (data of June 2026) | Recorded supply `nMoneySupply` is chain state; Lean V5 proves how it telescopes from per-block mint and fees | **External observation**; reconcilable once a node reports `nMoneySupply` (proposal P2) |

Reference class for PoS energy (an analogy, never a Curecoin measurement): the Cambridge Centre for Alternative Finance's 10 July 2026 bottom-up study of Ethereum reports about 7.87 GWh per year for roughly 8,522 nodes, a network-weighted average near 105 W per node. Per-node power in that range — times an unknown Curecoin node count — is the order of magnitude to expect for consensus energy; folding hardware drawing hundreds of watts per contributor dominates the total.

## 3. Clean money: findings and tractable steps

**What is already strong (and now checked).**
1. Issuance is fully specified in consensus code, and RLT-DSC-002 proves its key properties in Lean (V2 schedule and PoW total, V3 stake-rate range and monotonicity, V4 overflow boundary, V5 supply telescoping and fee destruction).
2. Fees in PoS blocks are destroyed (V5 `pos_fees_destroyed`), so they add no issuance.

**Gaps that limit auditability.**
1. The points → CURE rule and the payout ledger live with the distribution operator.
2. Registration outputs are burned at 0.01 CURE each but remain inside `nMoneySupply` (V5 `spendable_le`).
3. A user-facing supply report is absent from the RPC interface at baseline.

**Tractable steps.**

| Step | Kind | Status |
| --- | --- | --- |
| **P2 `getsupplyinfo` RPC** — recorded supply, tip mint, PoW cut-off, PoW subsidy bound recomputed from the consensus function, stake-rate bounds | Read-only node feature | **Implemented and tested** on `rlt-dsc-002-proposals` (output checked against the Lean-proved values) |
| **P3 comment alignment** — stake-rate comments state the checked caps (13 % pre-fork, 52 % post-fork) | Documentation | Implemented on proposals branch |
| **D1 Distribution certificate** — the operator publishes, per payout batch, a signed file of `(username, points delta, CURE paid, txid)` plus the rule version; anyone can check `paid = rule(points)` and that each `txid` exists | Operator-side, outside consensus | **Proposed** (specification sketch in §5) |
| **D2 Burned-output accounting** — a scan reporting the count of `CFA:/CF1–4:` registration outputs so that spendable supply = `nMoneySupply − 10,000 × count` | Read-only tooling | **Proposed** |

## 4. Clean datacenters: findings and tractable steps

**Key correspondence fact.** Folding@home points measure performance relative to a reference benchmark machine, plus a Quick Return Bonus. Points therefore track scientific throughput and speed, and carry no information about energy or carbon. CURE paid per point is thus a reward per unit of benchmark-normalised work; CURE per kWh and CURE per kgCO₂e are unknown quantities today.

**Measurement design using the SCI method (ISO/IEC 21031:2024).**

| SCI term | DSC instantiation | Measurement source |
| --- | --- | --- |
| R (functional unit) | One completed Folding@home work unit, or 10⁶ base points | `fah-client` log (project, run, clone, gen; credit) |
| E (energy) | Wall-power or device telemetry integrated over the work unit | Smart plug, IPMI, RAPL / `nvidia-smi` |
| I (carbon intensity) | Grid intensity for the contributor's region and hour | Grid operator or intensity service; hourly-matched CFE certificates for datacenters |
| M (embodied) | Hardware embodied emissions amortised over lifetime and share of use | Manufacturer LCA data |

A *clean datacenter* claim becomes checkable when E is measured per R and I is backed by hourly-matched carbon-free supply. Hourly matching is the 24/7 CFE approach that EnergyTag's Granular Certificate standard and Google's time-based certificates (T-EACs) implement; annual renewable-certificate matching gives a weaker claim.

**Tractable steps (each outside consensus).**

| Step | Kind | Status |
| --- | --- | --- |
| **S1 Measurement protocol** — a reproducible per-work-unit SCI record: `(WU id, credit, kWh, region, hour, gCO₂e/kWh, M share)` | Research protocol | **Proposed** for RLT-DSC-003 |
| **S2 Opt-in energy attestation** — folders voluntarily submit S1 records alongside the username; the operator publishes aggregate SCI per 10⁶ points | Operator-side, opt-in | **Proposed**; reward rules unchanged |
| **S3 Node footprint** — measure `curecoind` CPU time and power at idle and while staking, using the RLT-DSC-002 baseline build | Measurement | **Proposed** (requires a node synced to the chain, which this stage deliberately left out) |
| **S4 RLT arithmetic checks** — SCI aggregation (sums, unit conversions, per-R division) checked as exact rational arithmetic in RLT, separate from the empirical inputs | Verification | **Proposed** |

## 5. Distribution certificate sketch (D1)

```
batch:        <ISO date>, rule_version, operator signing key id
inputs:       F@H stats snapshot hash (team 224497), registration snapshot hash
records:      username, points_before, points_after, cure_paid_units, txid
invariants:   cure_paid_units = rule(points_after − points_before)   (rule published)
              Σ cure_paid_units = Σ outputs of the listed txids to registered addresses
              each username decodes from an on-chain registration (V1 / P1 round trip)
```

Every invariant above is exact integer arithmetic plus set membership, which suits RLT checking. The points themselves stay an external observation from Folding@home.

## 6. Evidence classification summary

| Class | Items in this assessment |
| --- | --- |
| Mathematical proof (Lean, checked) | PoW cut-off total, stake-rate range and monotonicity, overflow boundary, supply telescoping, fee destruction, registration round trip (V1–V5, P1) |
| Implementation correspondence | Compiled verbatim extraction; 6,000-case real-binary three-way check; baseline-vs-proposal differentials |
| External observations | Market descriptions, circulating supply, ~10 % average reward, "99 % efficient", oracle and cold-storage statements, Ethereum reference figures, Folding@home points method, SCI and 24/7 CFE standards |
| Proposed improvements | P2/P3 (implemented, unmerged), D1, D2, S1–S4 (specified) |

## Sources

- Curecoin descriptions: [CoinMarketCap](https://coinmarketcap.com/currencies/curecoin/), [CoinMarketCap markets](https://coinmarketcap.com/currencies/curecoin/markets/), [Crypto.com](https://crypto.com/en/price/curecoin), [Blockspot](https://blockspot.io/coin/curecoin/), [Bitcourier interview (2022)](https://bitcourier.co.uk/news/curecoin-interview)
- Folding@home points: [How are points determined?](https://foldingathome.org/faqs/points/how-are-points-determined/), [Points, stats & passkey](https://foldingathome.org/passkey/)
- PoS reference class: [CCAF, Ethereum After the Merge (2026)](https://www.jbs.cam.ac.uk/2026/new-report-maps-ethereums-climate-footprint-with-new-precision/)
- SCI: [ISO/IEC 21031:2024](https://www.iso.org/standard/86612.html), [Green Software Foundation SCI](https://greensoftware.foundation/standards/sci/)
- 24/7 CFE: [Google T-EACs](https://cloud.google.com/blog/topics/sustainability/t-eacs-show-promise-for-helping-decarbonize-the-grid), [Canary Media on EnergyTag](https://www.canarymedia.com/articles/corporate-procurement/can-24-7-carbon-free-energy-become-a-global-standard)
