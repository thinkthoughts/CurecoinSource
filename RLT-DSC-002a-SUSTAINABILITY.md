# RLT-DSC-002a — Sustainability Correspondence (revised)

Supersedes the classification in `RLT-DSC-002-SUSTAINABILITY-CORRESPONDENCE.md` where they differ (errata E5, E6). The earlier file stays unchanged.

## 1. Three separate ledgers

The assessment keeps three quantities apart. Each has its own unit and evidence, and the assessment draws no conversion between them unless a measured exchange rate supports it.

| Ledger | Unit | What measures it | Present evidence |
| --- | --- | --- | --- |
| **Monetary rewards** | CURE (base units) | Consensus code (emission) and payout transactions (science rewards) | Emission: Lean V2/V3/V5 + correspondence. Payouts: external (operator) |
| **Scientific utility** | Completed Folding@home work units; F@H points as a proxy | Folding@home servers and statistics | External. Points are benchmark-relative throughput plus speed bonuses; they are a proxy, distinct from scientific value itself |
| **Resource consumption** | kWh; kgCO₂e; embodied kgCO₂e | Metered power, grid intensity, hardware LCA | Unmeasured for Curecoin: consensus nodes and folding clients alike |

Statements of the form "X CURE per kWh" or "Y points per kgCO₂e" are therefore hypotheses until both ledgers are measured on the same boundary and time window.

## 2. Hypotheses (unmeasured)

| ID | Hypothesis | What would test it |
| --- | --- | --- |
| H-S1 | Energy used for Folding@home work rewarded by CURE exceeds the energy of Curecoin consensus nodes over the same period | E_fold and E_node measured per §3 over one window, with uncertainty intervals that separate |
| H-S2 | Curecoin consensus energy is of the same order as other proof-of-stake networks per node | Node power measured on reference hardware (S3) compared with published PoS node measurements |
| H-S3 | The PoS chain spends negligible energy on block production relative to node baseline | Δ power of `curecoind` staking versus idle on the same machine |

Mechanism (PoS with PoW disabled above 257,322) makes H-S1 and H-S3 plausible; plausibility is recorded as such and never as a measurement.

## 3. Measurement specification

**Boundaries (declared per measurement; mixing boundaries invalidates a comparison).**
- B1 device: wall power of the machine running the workload.
- B2 device + facility: B1 × PUE for datacenter-hosted machines.
- B3 network share: transfer energy for work-unit download/upload and chain sync (estimate, reported separately).
- B4 embodied: hardware embodied emissions allocated by time share.
- Out of boundary unless stated: Folding@home server infrastructure; exchange and wallet infrastructure.

**Equivalent-workload comparisons.** A comparison is valid only between workloads that produce the same functional unit R:
- Folding: R = one completed work unit of a named project (project, run, clone, gen), or 10⁶ base points of a named project. Comparisons across projects or hardware classes are reported as separate rows.
- Consensus: R = one node-day at the chain tip (idle), or one node-day while staking with a stated stake size.
- Energy per CURE is reported only as a derived ratio of two separately measured ledgers, never as a property of either workload.
- An "energy saved versus mining" claim requires a named counterfactual workload with its own measurement; this assessment registers no such counterfactual.

**Uncertainty budget (each term reported).**
- Meter accuracy class (e.g. ±1 % or ±0.5 W, whichever is larger) and sampling interval.
- Idle-baseline subtraction: incremental energy = workload power − idle power, with the idle measured on the same machine in the same session.
- Attribution: concurrent workloads on one machine are attributed by exclusive runs only.
- Work-unit variance: at least n ≥ 10 work units per project/hardware row; report mean and 95 % interval.
- Grid intensity: state average versus marginal intensity, source and time resolution (hourly where available); 24/7 carbon-free matching claims require hourly certificates.
- PUE: measured value with its period, or a declared assumption flagged as such.

**Record format (S1).** `WU id | project | hardware id | start/end UTC | kWh (B1) | idle kWh | PUE | region | gCO₂e/kWh (source, resolution) | embodied share | points credited | CURE paid (if any, with txid)`.

## 4. Status of earlier sustainability items

| Item | Status |
| --- | --- |
| P2 `getsupplyinfo` | Implemented and tested on `rlt-dsc-002-proposals`; unmerged |
| D1 distribution certificate | Specified (`RLT-DSC-003-ROADMAP.md` R2) |
| D2 registration-output accounting | Specified with classifier and proofs (`RltDsc002a/V5Burn.lean`); implementation in R3 |
| S1 energy record | Specified above; pilot in R4 |
| S3 node footprint | Specified (H-S2, H-S3); requires a synced node, deferred |
