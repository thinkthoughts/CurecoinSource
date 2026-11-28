# RLT-DSC-003 — Roadmap (prepared in RLT-DSC-002a)

Constraints carried forward: read-only; no wallet access; no live monetary activity; consensus unchanged; research branches unmerged; no upstream PRs. Each milestone ends with gate extension (new registered statements), negative controls, and an independent review.

## R1 — Read-only historical chain replay

**Goal.** Discharge the chain-data premises of V2, V4 and V5 against real history.

**Input pinning.** A chain snapshot (block files or bootstrap) obtained by the maintainers or downloaded by the researcher with explicit approval, identified by SHA-256 of every file and by the tip hash; the node runs with networking off (`-connect=0 -listen=0 -dnsseed=0`), wallet disabled, in a throwaway data directory.

**Obligations.**
1. V5 replay: for every block, recompute ΔSupply from transactions and compare with `nMint`/`nMoneySupply`; check `supply_telescopes` numerically from genesis to tip.
2. V2: actual PoW coinbase per height ≤ model subsidy + fees; report actual historical PoW issuance versus the maximum cumulative PoW subsidy (26,265,418.5 CURE).
3. V4 EC1: for every coinstake, Σ vᵢΔtᵢ over counted inputs; report the maximum and its margin to B = 537,492,542,941·COIN·86400.
4. Recorded-versus-circulating reconciliation: publish the aggregator's definition alongside recorded supply (errata E6).

**Acceptance.** Replay deterministic across two runs; every block checked; maxima reported with block hashes; gate extended with the replay certificate format.

## R2 — D1 distribution certificates

**Goal.** Make science payouts auditable end to end.

**Specification.** Per batch: date, rule version, operator key id; input snapshot hashes (F@H team stats, registration set); records `(username, points_before, points_after, cure_paid_units, txid)`; invariants `cure_paid = rule(Δpoints)`, Σ paid = Σ txid outputs to registered addresses, each username decodes under `decodeStrict`.

**Work.** Lean model of the invariants (exact integers); checker that validates a certificate file; synthetic positive/negative fixtures; outreach to the operator only with the maintainers' agreement.

**Acceptance.** Checker rejects every negative fixture with a named reason; certificate schema reviewed by the maintainers.

## R3 — D2 registration-output accounting

**Goal.** Report registration-output-adjusted supply at a pinned height.

**Specification.** Classifier `V5Burn.classify` (value 10,000; P2PKH template; well-formed payload); computed on the UTXO set at the pinned height; separate counts for (a) unspent classified, (b) spent classified (falsified classifications), (c) registrations decoded by `decodeStrict`.

**Assumption register.** A: classified unspent outputs are unspendable (RIPEMD-160∘SHA-256 preimage resistance for the specific 160-bit payload). Classifier false positives cost an adversary roughly 2³⁰ hash trials for the fixed bytes and marker; their effect is bounded by `spendable_error_bound` (10,000 units each).

**Acceptance.** Recorded = adjusted + burned reproduced numerically; (b) reported with transaction ids.

## R4 — S1 energy measurement pilot

**Goal.** First measured rows for the resource ledger.

**Work.** One reference machine; metered B1 power; ≥ 10 work units for one named project; idle baseline; node idle versus staking (H-S3) on an offline chain copy; uncertainty budget per `RLT-DSC-002a-SUSTAINABILITY.md` §3; SCI arithmetic checked exactly.

**Acceptance.** Every row carries boundary, uncertainty and source; hypotheses H-S1…H-S3 updated to measured, refuted, or still open.

## Sequencing

R1 → R3 (shares the replay) → R2 (needs operator data) ; R4 in parallel.
