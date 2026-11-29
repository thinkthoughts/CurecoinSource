# RLT-DSC-002c — Independent Reproduction and Portability

| Field | Value |
| --- | --- |
| Branch | `rlt-dsc-002c` (unmerged), parent `683557a7690ddf82e5ff2e6f81c98f6a3053a0ae` (`rlt-dsc-002b`) |
| Preserved | `master` `a3eb106`, `rlt-dsc-source-001` `a8ac58f`, `rlt-dsc-002` `af672cb`, `rlt-dsc-002-proposals` `3b6f6ae`, `rlt-dsc-002a` `398958c`, `rlt-dsc-002b` `683557a` |
| Policy | Additive only: no earlier mathematical module, gate, pipeline or evidence record is modified (CI stage S10 and the evidence registry enforce this) |
| Consensus | unchanged; no chain replay; no upstream submission |
| Review status | **Self-review complete; independent acceptance pending** |

## 1. The reported failure, reproduced

The unchanged RLT-DSC-002b pipeline (`rlt-dsc-002b/ci/run_ci_2b.sh 08c26b7`) was run in a Docker container equivalent to the reported VPS (`rlt-dsc-002c/env/Dockerfile.jammy-vps`: Ubuntu 22.04.5, GCC 11.4.0, Python 3.10.12, Git 2.34.1, Lean 4.15.0 installed, Lean 4.36.0 as the elan default, no Boost/OpenSSL-dev/BDB, networking disabled). It exits 1 with the same stage pattern the operator reported. Records: `rlt-dsc-002c/results/legacy-jammy/`.

| Stage | Result | Cause |
| --- | --- | --- |
| S0 identity | FAIL | `lean --version` at the repository root resolves to the operator default 4.36.0; the `dpkg-query` check requires node-build packages (K3, K4) |
| S1, S4, S6 | PASS | — |
| S2 RLT-DSC-001 evidence | FAIL | Git 2.34 rejects `ls-tree --format`; the legacy `$( … \| sha256sum)` swallows the error and records `tree_listing_sha256 e3b0c442…b855`, the SHA-256 of empty input (K1, K5); the `toolchain` line also records GCC 11 / Python 3.10 (K2) |
| S3 RLT-DSC-002 evidence | FAIL | the same `--format` usage error (rc 2), and the node build needs absent libraries (K1, K4) |
| S5, S7 gates | FAIL | both gates hash the baseline manifest that S2 had just **overwritten in place** (K2) |
| S8 controls | 1 of 46 fail | the positive control P0 fails at `E_evidence` on that overwritten file, so it is an environment failure, not a detection (K6) |
| S9 | FAIL | the nested RLT-DSC-002a pipeline repeats S0/S2/S3 |

Every mathematical check that ran passed. Each failure has one of three causes: portability, evidence regenerated in place, or missing dependencies.

## 2. Repairs

### K1 — Git portability
`rlt-dsc-002c/harness/tree_listing.py` builds the listing from `git ls-tree -r -z` (available in every supported Git). It reproduces Git's default C-style path quoting (`quote_c_style`, `core.quotePath=true`) and fails closed on any Git error, unparsable record or empty listing.

`test_tree_listing.py` checks the result:
- **T1:** on the pinned baseline the bytes equal the legacy `--format` listing: SHA-256 `0bc90bd7…6aa4a`, 390 entries.
- **T2a:** on a synthetic repository of 12 awkward paths (tab, newline, quote, backslash, DEL, BEL, UTF-8, CJK, spaces, leading dash, nested), the output equals a committed fixture produced by Git 2.43's `--format`. This runs on every Git version.
- **T2b:** the same comparison against live `--format`, wherever the local Git supports it.
- **T3a–d:** unknown revision, empty tree and failing git each produce exit 1 and no output.

### K2 — Evidence architecture
`registry/evidence_classes.json` classifies every committed result file (24, exactly the set present):
- **Invariant (19 files):** must regenerate byte-identically.
- **Mixed (1 file, `baseline_manifest.txt`):** its environment rule is registered explicitly. The `toolchain` line is environment metadata; every other line is invariant.
- **Execution record (4 files):** CI timing records and narrative records of specific past runs. They are preserved by their committed SHA-256 and never regenerated.

Two identities are kept separate and both pinned (`registry/pins.json`):
- `invariant_manifest.json`: SHA-256 of each invariant projection, derived from the committed files.
- `execution_manifest.json`: SHA-256 of each execution record and of the committed reference environment lines.

Each run also writes `run_record.json`, carrying its own `environment_identity_sha256`.

Regeneration writes only to an out-of-tree directory, and the gates check the pristine committed tree. The comparison requires regenerated invariant projections to equal the committed identities and reports regenerated environment lines next to the reference ones, never requiring them to match. Nothing was excluded to obtain acceptance:
- The only environment rule is the `toolchain` line, registered before any comparison.
- The invariant projection of `baseline_manifest.txt` retains the tree-listing digest. The legacy empty digest would still fail it.

### K3 — Toolchain selection
`run_002c.sh` exports `ELAN_TOOLCHAIN=leanprover/lean4:v4.15.0` (and `ELAN_HOME`). Every subprocess, every nested isolated copy and the controls inherit it. S1 verifies `lean` and `lake` report 4.15.0 at the repository root and inside the Lean project. The operator's default is read before and after the run with `ELAN_TOOLCHAIN` unset, and the run fails if it changed. In the 22.04 container it stays 4.36.0 throughout.

### K4 — Dependency preflight and profiles
`preflight.py` runs first and checks every requirement of the selected profile:
- Native libraries are proved by compile-and-link probes, not by package names.
- An unsatisfied profile exits **3, "unsupported environment"**, before any expensive stage. Exit 1 is reserved for mathematical or evidence failures.

| Profile | Verifies | Requires |
| --- | --- | --- |
| `lean` | Lean builds; RLT-DSC-002a gate (544 checks) and RLT-DSC-002b gate (603 constants); declaration identities; Lean evidence of RLT-DSC-002; F1, H5 and H6 cross-checks; documentation lint; RLT-DSC-002a controls; 46 baseline-verified RLT-DSC-002b controls; reproductions; tree-listing and fail-closed tests | git, python3 ≥ 3.8, bash, grep, sed, awk, elan with Lean 4.15.0 (lake included) |
| `core` | `lean` + RLT-DSC-001 compiled harnesses (8 evidence files) | + g++ (C++11) |
| `full` | `core` + baseline `curecoind` build and 6,000-case real-binary differential | + make, objcopy, Boost (system, filesystem, program_options, thread), OpenSSL dev, Berkeley DB C++, zlib |
| `auto` | the largest satisfied profile (default) | — |

### K5 — Fail-closed evidence generation
`regen_2c.py` mirrors the legacy generation commands with five safeguards:
- Every exit status is checked.
- `grep` exit 1 (no match) is distinguished from exit 2 (error).
- Each generator is all-or-nothing: its files are staged and published only on success.
- Empty outputs are rejected.
- Any output containing the empty-input SHA-256 digest is rejected.

`test_failclosed.py` exercises this:
- **R1** reproduces the defect: legacy `run_all.sh` with Git lacking `--format` exits 0 and records the empty-input digest.
- **F1:** regeneration under the same limitation yields the pinned digest.
- **F2–F5:** failing git, a failing g++ after the manifest step, a failing lake, and grep exit 2 each yield exit 1 with nothing published. For grep exit 2 the legacy pattern would have recorded "none found".
- **F6:** the emitter rejects empty data and the empty-input digest.

### K6 — Adversarial control isolation
`controls_2c.py` reuses the RLT-DSC-002b mutation set unchanged and runs the positive control first. If the RLT-DSC-002b gate fails on the unmutated copy, no control is evaluated and the run exits 3: baseline unverified, an environment problem.

A negative control counts only if three things match the values registered in `registry/control_expectations_2b.json`, taken from the verified committed record: its exit status, its **exact** failing-stage set, and the expected detection text. Any other outcome is reported as a missed detection or an unrelated failure. Legacy-format records are regenerated out of tree and compared byte-identically.

## 3. Executions

See §5 for the recorded runs.

## 4. Remaining limitations

- **Independent acceptance pending.** All executions in §5 are self-executions on one physical host (native 24.04 and Docker containers). The VPS has not yet run the RLT-DSC-002c runner.
- **Container equivalence is constructed.** The 22.04 container reproduces the reported versions and the reported failure pattern, but it is a container on a 24.04 kernel, not the operator's VPS.
- **Legacy pipelines stay non-portable.** `rlt-dsc-001/run_all.sh`, `rlt-dsc-002/run_all.sh`, and the RLT-DSC-002a/2b `run_ci*.sh` keep their Git ≥ 2.36 requirement and their in-place regeneration. They are preserved as historical records; `run_002c.sh` supersedes them for reproduction.
- **Profile coverage differs.** On `lean`, the RLT-DSC-001 compiled evidence (8 files) and the differential (1 file) are not regenerated. On `core`, the differential is not regenerated. Both gates still verify their committed hashes. The run record lists exactly what was regenerated.
- **Mixed-file rule.** The `toolchain` rule is the only environment exception; adding another would be a registry change subject to review.
- **Docker build CA.** The Docker images take an optional CA as a BuildKit secret, used here for a TLS-intercepting build proxy. The CA is appended to the image trust store during the build.
- **Model correspondence unchanged** from RLT-DSC-002/002a/002b; live-chain replay, D1, D2 and S1 are not started.
