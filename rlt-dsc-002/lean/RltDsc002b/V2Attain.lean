/-
RLT-DSC-002b · H4 — Scope of "attainment".

`V2Terms.max_cumulative_pow_subsidy_attained` is a statement about the abstract
per-height reward function: the function h ↦ reward h + fees h reaches the
bound. It asserts nothing about consensus-valid chain histories. In
particular, a height whose block is proof-of-stake has an empty coinbase
(CheckBlock, main.cpp:2185); `pos_height_strict` shows any such height with a
positive bound makes the total strictly smaller, so attainment by a real
history would require a full-subsidy PoW block at every height 1…HF_BLOCK —
a chain-data question with no existence proof here.
-/
import RltDsc002a.V2Terms

namespace RltDsc.V2Attain
open RltDsc.V2 RltDsc.V2Terms

theorem attained_in_abstract_model (fees : Nat → Nat) :
    sumFrom (fun h => reward h + fees h) 1 HF_BLOCK = modelScheduleSum + sumFrom fees 1 HF_BLOCK :=
  max_cumulative_pow_subsidy_attained fees

theorem sumFrom_le (f g : Nat → Nat) (a : Nat) :
    ∀ n, (∀ i, i < n → f (a + i) ≤ g (a + i)) → sumFrom f a n ≤ sumFrom g a n := by
  intro n; induction n with
  | zero => intro _; simp [sumFrom]
  | succ k ih => intro h; simp only [sumFrom]; have := ih (fun i hi => h i (by omega)); have := h k (by omega); omega

theorem sumFrom_lt (f g : Nat → Nat) (a : Nat) :
    ∀ n, (∀ i, i < n → f (a + i) ≤ g (a + i)) → (∃ j, j < n ∧ f (a + j) < g (a + j)) →
      sumFrom f a n < sumFrom g a n := by
  intro n; induction n with
  | zero => intro _ ⟨j, hj, _⟩; omega
  | succ k ih =>
    intro hle ⟨j, hj, hlt⟩
    simp only [sumFrom]
    by_cases hjk : j = k
    · subst hjk
      have := sumFrom_le f g a j (fun i hi => hle i (by omega)); omega
    · have := ih (fun i hi => hle i (by omega)) ⟨j, by omega, hlt⟩
      have := hle k (by omega); omega

/-- A history with an empty coinbase at some height h₀ ∈ [1, HF_BLOCK] whose bound
reward h₀ + fees h₀ is positive stays strictly below the maximum. -/
theorem pos_height_strict (cb fees : Nat → Nat) (hcb : ∀ h, cb h ≤ reward h + fees h)
    (h0 : Nat) (hr : 1 ≤ h0 ∧ h0 ≤ HF_BLOCK) (hempty : cb h0 = 0) (hpos : 0 < reward h0 + fees h0) :
    sumFrom cb 1 HF_BLOCK < modelScheduleSum + sumFrom fees 1 HF_BLOCK := by
  rw [← attained_in_abstract_model fees]
  apply sumFrom_lt
  · intro i _; exact hcb (1 + i)
  · exact ⟨h0 - 1, by omega, by rw [show 1 + (h0 - 1) = h0 by omega, hempty]; exact hpos⟩

end RltDsc.V2Attain
