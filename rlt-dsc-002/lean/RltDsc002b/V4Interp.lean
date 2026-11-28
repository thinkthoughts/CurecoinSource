/-
RLT-DSC-002b · H3 — Interpretation limits of the V4 condition results.

Four notions are distinct:
(a) the abstract constraints (value sum ≤ MAX_MONEY, input ages ≤ ASSESS−GENESIS)
    fail to imply EC1 — `abstract_constraints_not_imply_EC1`;
(b) arithmetic overflow of the model expression r·coinDays·33 for a specific
    abstract input list and rate — `witness_overflows_at_cap`;
(c) consensus validity of a coinstake (UTXO existence, kernel hash, minimum
    age, PoS target, signatures, block context) — NOT modelled here;
(d) historical reachability — chain data, NOT established here.
EC1 and EC2 are SUFFICIENT safety conditions: `EC1_not_necessary` exhibits an
EC1 violation without overflow at a reachable rate.
-/
import RltDsc002a.V4Conditions

namespace RltDsc.V4Interp
open RltDsc.V4 RltDsc.V4Conditions

/-- One abstract input: MAX_MONEY base units aged from genesis to the assessment
instant. A list of numbers, not a transaction. -/
def witness : List (Nat × Nat) := [(MAX_MONEY, ASSESS - GENESIS)]

theorem abstract_constraints_not_imply_EC1 :
    valueSum witness ≤ MAX_MONEY ∧ (∀ x ∈ witness, x.2 ≤ ASSESS - GENESIS) ∧ ¬ EC1 witness :=
  ⟨by simp [witness, valueSum], by intro x hx; simp [witness] at hx; subst hx; simp,
   by unfold EC1 witness; decide⟩

/-- For this abstract witness and the post-HF cap rate, the model product exceeds
INT64_MAX. Whether any consensus-valid coinstake has these inputs is outside
this statement. -/
theorem witness_overflows_at_cap : INT64_MAX < 520000 * coinDays witness * 33 := by decide

/-- EC1 is not necessary: an input list violating EC1 whose product fits int64
at the minimum reachable post-HF rate 47,500. -/
theorem EC1_not_necessary :
    ∃ (r : Nat) (ins : List (Nat × Nat)), 47500 ≤ r ∧ r ≤ 520000 ∧ ¬ EC1 ins ∧
      r * coinDays ins * 33 ≤ INT64_MAX :=
  ⟨47500, [(B, 1)], by decide, by decide, by unfold EC1; simp [valueAge], by decide⟩

end RltDsc.V4Interp
