# RLT-DSC-002b — Independent Review Repairs

| Field | Value |
| --- | --- |
| Branch | `rlt-dsc-002b` (unmerged), parent `398958c8cde739327f6c6051ff1d44fa05e14d9b` (`rlt-dsc-002a`) |
| Preserved | `master` `a3eb106`, `rlt-dsc-source-001` `a8ac58f`, `rlt-dsc-002` `af672cb`, `rlt-dsc-002-proposals` `3b6f6ae`, `rlt-dsc-002a` `398958c` |
| Evidence policy | All RLT-DSC-001/002/002a Lean sources, gates and results stay byte-identical; repairs are additive (`RltDsc002b`, `RltDscGate`, `rlt-dsc-002b/`) |
| Consensus | unchanged; no chain replay; no upstream submission |
| Review status | **Self-review complete; independent acceptance pending** |

Each finding below lists the reproduction, the repair, and the regression test. The reproduction runs the unchanged RLT-DSC-002a gate against the same mutations that the new gate must reject; results are in `rlt-dsc-002b/results/reproductions.txt` and `negative_controls_2b.txt`.

## H1 — Evidence manifest completeness

**Reproduction.** The RLT-DSC-002a gate derived its inventory from the manifest it was checking. On copies, it accepts an empty manifest, an incomplete one, an expanded one, a duplicated key (it silently keeps the last value), a `..` path, an absolute path outside the evidence root, and a symlinked evidence file. It detects only incorrect and malformed hashes (`reproductions.txt`, H1 rows).

**Repair** (`rlt-dsc-002b/gate/gate2b.py`, `check_evidence`):
1. The required inventory `evidence_inventory.txt` (21 paths) is registered by hand, separately from the manifest. Its SHA-256 and count are pinned in `acceptance.json`.
2. The manifest is parsed with duplicate-key rejection and must be a non-empty object whose key set equals the inventory exactly. Missing keys report "incomplete"; extra keys report "expanded".
3. Every path must be relative, normalized, from a safe character set, free of `..` and empty components, free of symlinks at every component (`lstat`), a regular file, and inside the evidence root.
4. Hashes must be 64 lowercase hex characters, must match the file, and every `fails=` count must be 0.

**Regression tests.** There are 11 H1 controls: empty, incomplete, expanded, duplicated, `..`, absolute, incorrect hash, malformed hash, symlink, inventory edited, inventory emptied. Each must fail with its own message.

**Trust root.** `acceptance.json` and `evidence_inventory.txt` are the reviewed, committed root of trust. CI runs from a clean clone of an exact commit, so tampering with them shows up as a different commit.

## H2 — Declaration inventory and identity

**Reproduction.** The RLT-DSC-002a `isAuto` excluded declarations by name: internal components, 16 fixed suffixes, `eq_*`, `match_*` and `proof_*`. It also excluded them by environment flags (aux recursor, no-confusion, projection, matcher). Excluded declarations skipped G5 (axioms), G6 (dependencies), G7 (forbidden constructs), G8 (registration) and the text manifest.

For each of the 20 name patterns, I appended a doc-commented `axiom … : False` plus a theorem proving `1 = 2` from it, both with names matching the pattern. The doc comment also slipped past the RLT-DSC-002a line-start token scan. Lean accepted all 20 declarations, and the RLT-DSC-002a gate passes every one of them (`reproductions.txt`, H2 rows). The flag-based exclusion reproduces through `import Lean` and `markAuxRecursor`.

The complete inventory also uncovered what the exclusions had been hiding all along: 265 compiler code-generation artefacts. These are 14 unsafe `_spec_N` axioms and 251 unsafe or partial `_cstage*`, `_closed_*`, `_lambda_*` and `_unsafe_rec` definitions.

**Repair** (`RltDscGate/Core.lean`, `RltDscGate/Gate.lean`):
1. **Complete inventory by provenance.** Every constant whose defining module (the environment's module index, set by Lean from the declaring `.olean`) is a library module is inventoried. Nothing is excluded by name or flag.
2. **Kernel-enforced isolation.**
   - Safe constants (338) get the full checks: G5 axiom allowlist, G6 dependency modules, G7 (no safe axiom, opaque, quot, `@[extern]` or `@[implemented_by]`) and G10 (safe constants reference only safe constants).
   - Unsafe or partial constants are accepted only when they carry **no source declaration ranges**, which every elaborated declaration has. That identifies the 265 compiler artefacts.
   - The Lean kernel forbids safe declarations from referencing unsafe ones, so no theorem can depend on an artefact. G10 re-checks that.
3. **Module provenance protection (G9).** Library modules may import only `Init` and library modules. That blocks the meta-programming (`import Lean`, environment-flag manipulation, `addDecl`) needed to forge provenance.
4. **Identity components.** Each constant is serialized canonically as a hash-consed node table of its `Expr` DAG, then hashed with SHA-256 per component:
   - `meta`: kind, module, universe parameters, safety, reducibility and kind-specific headers.
   - `stmt`: **statement identity** (the type).
   - `proof`: **proof-term identity**, for theorems only.
   - `defn`: **definition identity**, covering definition bodies and recursor rules.

   Counts: 603 `meta`, 603 `stmt`, 206 `proof`, 377 `defn`. The RLT-DSC-002a text manifest hashed printed types for all declarations and printed values for definitions only, so it recorded **no** proof-term identity. Its apparent detection of a proof change turned out to be spurious. The control replaces the proof of `RltDsc.V2.table_length` (`by decide` → `rfl`), and the RLT-DSC-002a gate does fail it, but only because a hygiene-scoped binder name (`x._@.RltDsc.V2PowSchedule._hyg.407` → `…404`) changed in the printed body of the unrelated `RltDsc.V2.sumFrom`. That is text instability, not proof-term identity. The `proof` component is the repair: in the same control, the RLT-DSC-002b gate reports only `:proof` differences, among them `RltDsc.V2.table_length:proof`, with every statement and definition identity unchanged.
5. **Token scan.** Block comments, line comments and string literals are removed before scanning, so a doc-comment prefix can't hide a keyword.

**Identity scope.**
- Bound variables are de Bruijn indices and binder names are omitted. The names carry no logical content, and their hygiene scopes change whenever unrelated text earlier in a file changes, so identity is exact up to alpha-equivalence.
- Binder information (explicit, implicit and so on) is kept; `mdata` contents are omitted, since the kernel ignores them.
- **Statement identity** and **definition identity** are stable under unrelated edits.
- **Proof-term identity** is a reproducibility pin. Automation such as `omega` and `simp` can produce a different but valid proof term when the elaboration context changes: in the control above, `RltDsc.V2.reward_bracket1:proof` changes along with `table_length:proof`, though only `table_length` was edited. A proof-identity mismatch with unchanged statement identity therefore calls for re-review and leaves the logical claim the same (proof irrelevance); it fails the gate until it is re-recorded.

**Regression tests.**
- 20 excluded-name patterns.
- 1 flag-based exclusion.
- 1 proof-term change.
- Authored `unsafe` and `partial` definitions.
- `@[implemented_by]`.
- Plus the earlier controls: `sorry`, `native_decide`, weakened statement, definition drift, deleted theorem, tampered statement, tampered identity registry, build break, evidence content.

## H3 — Overflow correspondence

**Reproduction.** RLT-DSC-002a §5 and errata E3 called `consensus_bounds_insufficient_at_assessment` the proof that "the consensus constraints alone admit a violating coinstake". The theorem's elaborated statement (`RltDscSpec/Statements.lean`) contains no coinstake, block, UTXO, signature, kernel-hash or target predicate. It quantifies over a list of number pairs.

**Repair** (`RltDsc002b/V4Interp.lean`). Four notions are now separated:
- (a) `abstract_constraints_not_imply_EC1`: the abstract value and age bounds fail to imply EC1.
- (b) `witness_overflows_at_cap`: for that abstract input list at the 520,000 cap rate, the model product exceeds `INT64_MAX`.
- (c) Consensus validity of a coinstake: not modelled.
- (d) Historical reachability: chain data, not established.

EC1 and EC2 are sufficient safety conditions. `EC1_not_necessary` exhibits an EC1 violation whose product fits int64 at the minimum reachable rate of 47,500, so EC1 is not necessary; no necessity theorem exists.

**Regression tests.** The three theorems are registered as independent statements (G3). `doc_lint.txt` checks that this report contains no unconditional reachability or necessity wording.

## H4 — Subsidy attainment

**Reproduction.** RLT-DSC-002a §3 and errata E2 said the bound was "attained by full-subsidy histories". `max_cumulative_pow_subsidy_attained` quantifies over a function `fees : Nat → Nat` and evaluates `reward h + fees h`. It encodes no block kind, timestamp, difficulty or validity rule.

**Repair** (`RltDsc002b/V2Attain.lean`). `attained_in_abstract_model` restates the result as attainment within the abstract per-height reward model. `pos_height_strict` proves that any height in 1…257,322 with an empty coinbase (every proof-of-stake block, `main.cpp:2185`) and a positive bound leaves the total strictly below the maximum. No existence proof of a consensus-valid attaining history is given; whether real history attains the bound is chain data (RLT-DSC-003 R1).

**Regression tests.** Both theorems are registered (G3), and `doc_lint.txt` checks the wording.

## H5 — Strict decoder domain

**Reproduction.** `strict_accepts_empty` (Lean, `decide`) shows that `decodeStrict [pad20 prefixA] = some []`: the RLT-DSC-002a strict decoder accepts the empty username, while P1 rejects it. `crosscheck_2b.txt` shows the same thing executably, in the row "H5 empty registration".

**Repair** (`RltDsc002b/DecodeP1.lean`). `decodeP1` requires the P1 policy (`accepts`: non-empty, ≤ 64 bytes, every byte 32–126). Proved:
- `decodeP1_rejects_empty_registration` and `decodeP1_never_empty`.
- `decodeP1_sound` and `decodeP1_complete` over every permutation.
- `decodeP1_perm`.
- `accepts_bytes`: the registered byte bounds.

The models use `List Nat`, so model bytes are unrestricted naturals:
- `decodeP_nat_domain` shows the unrestricted decoder accepts a payload byte of 300.
- `decodeP1_payload_bytes` proves every list `decodeP1` accepts consists of values below 256.
- The classifier `V5Burn.classify` also operates over naturals: `crosscheck_2b.txt` shows it flags payloads containing 256 and 300. On the chain, script bytes are below 256.

**Regression tests.** 76 vectors in which Lean and an independent Python implementation agree for `decodeP`, `decodeStrict`, `decodeP1` and `classify` (67 genuine permutations plus 9 targeted rows, including the empty-name, NUL, 0x7F, 256 and 300 cases).

## H6 — Registration classification

**Reproduction.** RLT-DSC-002a §6 wrote that a spent classified output "is a falsified classification". That phrasing conflates classifier membership with the unspendability assumption, and output-level membership with transaction-level genuineness.

**Repair** (`RltDsc002b/Classification.lean`). Four notions:
- **Genuine registration (transaction level).** `genuineTx`: the outputs are a permutation of the encoding of a P1-accepted name. Equivalent to `decodeP1` acceptance (`genuineTx_iff_decodable`).
- **Classifier membership (output level).** `classify`.
- **Spendability.** An abstract predicate.
- **Observed spending.** A chain event. The premise is that a spend accepted by a valid chain demonstrates spendability.

Proved relations:
- `genuineTx_outputs_classified`: genuine implies every output is classified.
- `classified_not_genuine`: a lone `CF2:` output is classified yet not genuine.
- `observed_spend_falsifies_A`: an observed spend of a classified output falsifies Assumption A for every UTXO set containing that output.

What an observed spend falsifies: exactly that premise, for those UTXO sets. It leaves the decoder theorems, `classify_genuine` and the unconditional error bound intact. It also does not decide whether the output was genuine (then cryptographic assumption A1, preimage resistance, failed) or a look-alike (A2, classifier imprecision).

The conditional inequality (`conditional_supply_inequality`, premise A) and the unconditional bound (`unconditional_error_bound`, 10,000 units per spendable classified output) are preserved.

**Regression tests.** The registered theorems, plus `crosscheck_2b.txt` rows for the lone `CF2`, lone short `CF1` and non-canonical split cases: all classified, none decodable.

## Gate summary

`RLT-GATE-2b: PASS constants=603 safe=338 compiler_artefacts=265 modules=16 statements=61`. Identity counts: meta 603, stmt 603, proof 206, defn 377. Evidence: 21 inventoried files.

## Pipeline

`rlt-dsc-002b/ci/run_ci_2b.sh [COMMIT]` runs every stage in a fresh clone with isolated `.lake`, baseline worktree and `TMPDIR`:
- **S0** identities.
- **S1** upstream unchanged.
- **S2–S3** RLT-DSC-001/002 evidence regenerated byte-identically.
- **S4** RLT-DSC-002a F1 cross-check regenerated.
- **S5** RLT-DSC-002a gate.
- **S6** `crosscheck_2b`, `identity_summary` and `doc_lint` regenerated byte-identically.
- **S7** RLT-DSC-002b gate.
- **S8** reproductions and negative controls regenerated byte-identically.
- **S9** the complete RLT-DSC-002a pipeline at its own commit `b6c278c`, for exact evidence identity.

## Remaining limitations

- Independent acceptance is pending. A reviewer should confirm the 61 independent statements, regenerate `decl_identity.json` and `evidence_manifest.json` from a clean checkout with `gate2b.py --record`, and add their own mutations.
- Provenance of compiler artefacts rests on two things: the absence of declaration ranges, and G9 blocking meta-programming in library modules. A macro that produces an `unsafe` declaration without source positions is a residual case. The kernel's safe/unsafe isolation (re-checked by G10) keeps any such declaration unreachable from theorems and from the safe definitions the harnesses evaluate.
- Identity is exact up to alpha-equivalence and depends on the pinned toolchain's elaboration and compiler output; a toolchain change requires re-recording and review.
- The Lean models remain models: correspondence to the C++ is as stated in RLT-DSC-002/002a, and V5 and the classifier correspond by reading.
- Chain replay, D1 certificates, D2 accounting and energy measurement stay in the RLT-DSC-003 roadmap; none was started.
