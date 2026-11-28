# RLT-DSC-002a — Verification Hardening and Specification Correspondence

| Field | Value |
| --- | --- |
| Branch | `rlt-dsc-002a` (unmerged), parent `af672cb71d3377137f4ba459268c997929591923` (`rlt-dsc-002`) |
| Preserved | `master` = baseline `a3eb106715638e316eb03af383dc27aad2e89536`; `rlt-dsc-source-001`; `rlt-dsc-002`; `rlt-dsc-002-proposals` (P1–P4, unmerged) |
| Upstream source | byte-identical to the baseline on this branch (CI stage S1) |
| Consensus | unchanged |
| Companions | [`RLT-DSC-002a-ERRATA.md`](RLT-DSC-002a-ERRATA.md), [`RLT-DSC-002a-SUSTAINABILITY.md`](RLT-DSC-002a-SUSTAINABILITY.md), [`RLT-DSC-003-ROADMAP.md`](RLT-DSC-003-ROADMAP.md) |
| Review status | **Self-review complete; independent acceptance pending** (§9) |

## 1. Layout

| Path | Content |
| --- | --- |
| `rlt-dsc-002/lean/RltDsc/` | RLT-DSC-002 library V1–V5, byte-identical (evidence stability) |
| `rlt-dsc-002/lean/RltDsc002a/` | New: `V1Perm` (F1), `V2Terms` (F2), `V4Conditions` (F4), `V5Burn` (F5) |
| `rlt-dsc-002/lean/RltDscSpec/` | New: `Statements` (independent statements), `Registry` (pinned declarations), `Core`/`Gate` (checker) |
| `rlt-dsc-002/lean/gate/` | Lean entry points: `run_gate.lean`, `dump.lean`, `record.lean` |
| `rlt-dsc-002a/gate/` | `gate.py` (fail-closed wrapper), `acceptance.json`, `decl_sha256.json`, `evidence_manifest.json`, `negative_controls.py` |
| `rlt-dsc-002a/harness/` | `f1_decoder_crosscheck.py` |
| `rlt-dsc-002a/ci/` | `run_ci.sh` (isolated pipeline), `rlt-dsc-verify.yml.design` (inactive workflow design) |
| `rlt-dsc-002a/results/` | Evidence records |

## 2. F1 — Permutation-invariant reference decoder

**Scope distinction.** `decodeP` and `decodeStrict` are the RLT-DSC **reference decoders**: specifications against which Research Core's deployed decoder can be compared. The deployed decoder lies outside the repository; its behaviour stays an external dependency until the operator supplies it or its outputs (roadmap R2/R3).

**Definition.**
1. The marker is byte 2 of the payload.
2. Chunk *i* is the unique payload with marker 49 + *i*, selected by filtering, so input order is irrelevant.
3. A single-output list must carry marker 65 ("A").
4. The candidate name is re-encoded, and the decoder accepts it only if the re-encoding is a permutation of the input.

`decodeStrict` additionally requires every name byte to be printable ASCII (0x20–0x7E, the P1 domain).

| Theorem | Statement |
| --- | --- |
| `decodeP_perm` | `ps ~ qs → decodeP ps = decodeP qs` for **all** inputs |
| `decodeP_sound` | `decodeP ps = some u → ∃ e, encode u = some e ∧ e ~ ps` (accepted lists are exactly reorderings of genuine encodings) |
| `decodeP_complete` | every permutation of the encoding of a NUL-free name of ≤ 64 bytes decodes to that name |
| `reject_duplicate` | ≥ 2 payloads with one marker → none |
| `reject_missing` | multi-output list lacking marker 49 + *i*, *i* < length → none |
| `reject_bad_marker` | marker outside {65, 49…52} → none |
| `reject_A_in_multi`, `reject_bad_length`, `reject_empty` | the corresponding malformed inputs → none |
| `decodeStrict_sound`, `decodeStrict_complete` | printable names: exact acceptance on all permutations |

**Executable cross-check** (`results/f1_decoder_crosscheck.txt`): Lean-evaluated `decodeP`/`decodeStrict` agree with an independent Python decoder on 93 genuine permutation vectors (every ordering of 11 names, 1–4 outputs) and 13 adversarial lists. Two adversarial lists turned out to be genuine encodings of *other* names, and the test records them as such:
- **Swapped markers** decode to the name with its chunks reordered. Markers define order and carry no authentication.
- **A non-zero byte after the padding** forms the baseline encoding of a name containing NUL bytes. `decodeP` accepts it; `decodeStrict` rejects it.

## 3. F2 — Issuance terminology

| Term | Definition | Status |
| --- | --- | --- |
| Model schedule sum | Σ integer subsidy table, heights 1…257,322 = 26,265,418,500,000 units | Lean `modelScheduleSum_eq` |
| Maximum cumulative PoW subsidy | Largest total coinbase net of reclaimed fees consensus permits over heights 1…257,322 | Lean: bound `max_cumulative_pow_subsidy_bound` and attainment `…_attained`; equals the model schedule sum under the correspondence premise (C++ table = model; RLT-DSC-001 compiled check) |
| Actual historical issuance | What blocks really minted (PoW coinbases, PoS stake rewards, net of destroyed fees) | Chain data — R1 |
| Recorded supply | `nMoneySupply` at a block index | Node state; V5 telescoping proved; numerical replay R1 |
| Circulating supply | Third-party aggregator figure under its own definition | External |

Earlier wording ("reachable PoW subsidy/emission") is corrected in errata E2.

## 4. F3 — Verification gate

**Policy (fail closed).** `gate.py` passes only if every stage passes; an exception in any stage is a failure.

| Stage | Check |
| --- | --- |
| I | Baseline commit and tree present; parent commit present; Lean toolchain = `leanprover/lean4:v4.15.0` |
| B | `lake build RltDsc RltDsc002a RltDscSpec` succeeds |
| L | Lean checker `RltDscSpec.gateMain` prints exactly `RLT-GATE: PASS checks=544 declarations=167 registered=167 statements=42`; its checks: **G1** every registered declaration exists; **G2** kind (theorem/definition/…) matches; **G3** 42 headline theorem types are `Expr`-equal to independently written statements in `RltDscSpec/Statements.lean`; **G4** 32-bit type/value fingerprints match the registry; **G5** axioms ⊆ {`propext`, `Quot.sound`, `Classical.choice`} (catches `sorryAx`, `Lean.ofReduceBool` from `native_decide`, user axioms); **G6** dependency closure only through `Init` or library modules; **G7** no `axiom`, `opaque`, unsafe/partial definition, `@[extern]`, `@[implemented_by]` in library modules; **G8** no unregistered declaration in library modules |
| D | SHA-256 of every declaration's full printed type and value equals `decl_sha256.json` (strengthens the 32-bit G4 fingerprints) |
| T | Forbidden tokens absent from library sources (belt and braces beside G5/G7) |
| E | SHA-256 of 14 evidence files equals `evidence_manifest.json`; every `fails=` count is 0 |

**Adversarial regression tests** (`results/negative_controls.txt`). Each control runs in its own temporary copy and must exit 1 *with its expected failure text*, so a run that fails for some other reason counts as a test failure. 13/13 behave as specified:

| Control | Detected by |
| --- | --- |
| P0 unmodified | PASS |
| N1 `sorry` in `ratePost_range` | G5 `sorryAx`, T |
| N2 user axiom used by a theorem | G7, G5, D, T |
| N3 `native_decide` | G5 `Lean.ofReduceBool`, T |
| N4 weakened headline (stronger premise in `reward_tail`) | G3, G4, D |
| N5 definition drift with proofs intact (`GENESIS` + 1) | G4, D |
| N6 deleted theorem | G1, D |
| N7 unregistered declaration depending on `Lean.Json` | G6, G8, D |
| N8 `@[implemented_by]` | G7, G8, T |
| N9 tampered registry fingerprint | G4 |
| N10 tampered independent statement | G3 |
| N11 build break | B |
| N12 tampered evidence (`fails=1`) | E |

**Trust boundary of the gate.** The registry and `decl_sha256.json` were generated from this library by `recordMain` at self-review; the independent statements were written by hand. The gate therefore detects any *change* after self-review, and G3 independently checks the 42 headline statements; whether the registered content is the right content is the subject of independent review (§9). The Lean kernel, the toolchain binary and `Init` are trusted.

## 5. F4 — Overflow reachability and registered external conditions

Consensus code is unchanged. The corrected position is that reachability of the V4 overflow region is a chain-data question (errata E3).

| Item | Content | Status |
| --- | --- | --- |
| EC1 (exact premise) | For each coinstake, Σ vᵢΔtᵢ over counted inputs < B = 537,492,542,941 × 10⁶ × 86,400 (base-unit·seconds) | `safe_of_EC1`; checkable by replay (R1) |
| EC2 (sufficient) | Value bound S and age bound T with S·T < B | `EC1_of_EC2` |
| Consensus-enforced part | MoneyRange caps input value at MAX_MONEY | Source correspondence (`main.cpp:1456`) |
| Horizon of the consensus part | Discharges EC2 for ages ≤ 297,688,177 s, i.e. until 2023-09-27 | `maxmoney_horizon` |
| At the assessment date | Consensus constraints alone admit a violating coinstake | `consensus_bounds_insufficient_at_assessment` |
| Conditional horizons | If the value of any coinstake stays ≤ 30,000,000 CURE: ages ≤ ≈ 49.05 years; ≤ 23,226,285 CURE: ≈ 63.4 years | `horizon_30M`, `horizon_premine` (inputs external) |

The observed effect on this build is that the reward limit wraps negative, so a coinstake would be rejected. That is undefined behaviour, observed on one build, and carries no guarantee.

## 6. F5 — Registration-output accounting

| Figure | Definition |
| --- | --- |
| Recorded supply | Σ value of unspent outputs (obligation: equals `nMoneySupply`, R1) |
| Registration-output-adjusted supply | Σ value of unspent outputs **not** flagged by `classify` |
| Total spendable supply | Σ value of outputs someone can spend — abstract, beyond chain data |

**Classifier `classify`.**
- The output value is exactly 10,000 units.
- The script is the 25-byte P2PKH template.
- The payload has bytes 0, 1 and 3 equal to `C`, `F` and `:`, with marker ∈ {A, 1…4}.
- After the first NUL in the data bytes, only NULs follow.

The accounting is defined on the UTXO set, so spent outputs are excluded. A spent classified output is a falsified classification, and roadmap R3 reports those separately.

| Theorem | Meaning |
| --- | --- |
| `recorded_split` | recorded = adjusted + burned |
| `classify_genuine` | every output the wallet encoder produces for a NUL-free name is classified (no false negatives on genuine registrations) |
| `spendable_le_adjusted` | under Assumption A, spendable ≤ adjusted |
| `spendable_error_bound` | without A, spendable ≤ adjusted + 10,000 × (number of spendable classified outputs) |
| `assumption_A_needed` | a concrete UTXO set where spendable > adjusted, so A is necessary |

**Cryptographic assumptions.**
- **A1: genuine registrations stay unspendable.** This needs a preimage of RIPEMD-160∘SHA-256 for a specific 160-bit value (assumed infeasible).
- **A2: deliberate false positives are cheap but bounded.** A deliberately spendable look-alike needs only about 2³⁰ trials, because the pattern fixes about 30 bits. That is cheap, which is why the classifier also requires the exact 10,000-unit value: each false positive then shifts the adjusted figure by at most 0.01 CURE.
- **A3: names with NUL bytes evade the classifier.** Registrations of names containing NUL bytes (accepted by the baseline encoder) can be unclassified (false negatives); P1 removes that class.

## 7. Sustainability correspondence

Revised in `RLT-DSC-002a-SUSTAINABILITY.md`:
- **Three ledgers:** monetary rewards, scientific utility and resource consumption are kept separate.
- **Hypotheses:** folding-energy dominance is unmeasured hypothesis H-S1, alongside H-S2 and H-S3.
- **Measurement rules:** boundaries B1–B4, equivalent-workload rules, an uncertainty budget and the S1 record format.

## 8. P6 — CI design

`rlt-dsc-002a/ci/run_ci.sh [COMMIT]` clones the exact commit into a fresh temporary directory, with its own `.lake`, its own baseline worktree and its own `TMPDIR`. It then runs:

| Stage | Acceptance criterion |
| --- | --- |
| S0 identity | Baseline tree `fed743db…`; Lean 4.15.0; compiler and library versions recorded |
| S1 upstream unchanged | 0 non-research paths differ from the baseline |
| S2 RLT-DSC-001 evidence | Regenerated results byte-identical to committed |
| S3 RLT-DSC-002 evidence | Lean V1–V5, baseline node build and three-way differential regenerate byte-identically |
| S4 F1 cross-check | Regenerated byte-identically |
| S5 gate | PASS (positive control) |
| S6 negative controls | All 13 behave as specified; regenerated record byte-identical |

The pipeline passes only if all seven stages pass. `ci/rlt-dsc-verify.yml.design` is a GitHub Actions design using no third-party actions, with pinned apt versions and a SHA-256-pinned `elan` installer. It is stored outside `.github/workflows`, so pushing this branch triggers no runs; installing it is a maintainer decision. The proposals branch can reuse S0–S5 with `run_proposals.sh` as an additional stage.

## 9. Self-review versus independent acceptance

| Item | Self-review (this session) | Independent acceptance |
| --- | --- | --- |
| Lean proofs V1–V5, F1, F2, F4, F5 | Kernel-checked; gate PASS | Pending: a reviewer outside this session must confirm the statements in `RltDscSpec/Statements.lean` express the intended claims |
| Registry and declaration manifest | Generated by `recordMain`, reviewed by listing | Pending: reviewer re-generates with `gate/record.lean` and `gate.py --record` on a clean checkout and compares |
| Negative controls | 13/13 | Pending: reviewer adds their own mutations |
| CI pipeline | Run on the committed branch (`results/ci_record.json`) | Pending: reviewer runs `run_ci.sh` on their machine |
| Errata and terminology | Written | Pending |

This document makes no claim of independent acceptance.

## 10. Remaining limitations

- Correspondence from the Lean models to the C++: strong for V1/V2 (verbatim compilation) and V3/V4 (real-binary differential); by reading for V5 and the new F5 classifier, which is a specification and has no counterpart yet in C++ or Research Core.
- Research Core's deployed decoder and payout process are unexamined.
- The 32-bit `Expr` fingerprints in G4 are a drift detector; SHA-256 of printed text (stage D) is the stronger pin, and it depends on the pinned toolchain's printer.
- The token scan reads line comments only; block comments are scanned as code, which fails closed.
- EC1/EC2 inputs, all sustainability measurements and circulating-supply definitions are external; nothing here measures energy.
- P1–P4 stay unmerged; P4 and P5 would change consensus and need maintainer review, coordinated activation and historical replay.

## 11. Reproduction

```bash
git clone https://github.com/thinkthoughts/CurecoinSource && cd CurecoinSource
git checkout rlt-dsc-002a
# toolchain: Lean 4.15.0 via elan; g++; python3; libboost-all-dev libssl-dev libdb++-dev
rlt-dsc-002a/ci/run_ci.sh            # full isolated pipeline, all stages, fail closed
# or individual stages:
python3 -I rlt-dsc-002a/gate/gate.py
python3 -I rlt-dsc-002a/gate/negative_controls.py
python3 -I rlt-dsc-002a/harness/f1_decoder_crosscheck.py rlt-dsc-002/lean
```
