/-
RLT-DSC-002a · F2 — Issuance terminology, made precise.

Five quantities are kept distinct throughout RLT-DSC-002a:

1. **Model schedule sum** `modelScheduleSum` — Σ of the integer subsidy table
   over heights 1…HF_BLOCK. A number about the model: 26,265,418,500,000 units.
2. **Maximum cumulative PoW subsidy** — the largest total coinbase value net
   of reclaimed fees that consensus permits over heights 1…HF_BLOCK, given
   (a) the per-block coinbase bound (main.cpp:1738) and (b) the PoW cut-off
   (main.cpp:2255). Proven here to equal the model schedule sum (upper bound
   plus attainment), under the correspondence premise that the C++ table equals
   `reward`.
3. **Actual historical issuance** — what miners and stakers really created;
   chain data (external, RLT-DSC-003 replay).
4. **Recorded supply** — `nMoneySupply` at a block index, node state
   (V5 proves how it telescopes).
5. **Circulating supply** — a third-party aggregator figure with its own
   definition (external).

Only (1) and (2) are statements of this library.
-/
import RltDsc.V2PowSchedule

namespace RltDsc.V2Terms
open RltDsc.V2

def modelScheduleSum : Nat := sumFrom reward 1 HF_BLOCK

theorem modelScheduleSum_eq : modelScheduleSum = 26265418500000 := reachable_pow_subsidy

theorem sumFrom_add (f g : Nat → Nat) (a : Nat) :
    ∀ n, sumFrom (fun h => f h + g h) a n = sumFrom f a n + sumFrom g a n := by
  intro n; induction n with
  | zero => simp [sumFrom]
  | succ k ih => simp only [sumFrom, ih]; omega

/-- Upper bound: every history respecting the per-block coinbase bound on
heights 1…HF_BLOCK has total coinbase ≤ model schedule sum + reclaimed fees. -/
theorem max_cumulative_pow_subsidy_bound (cb fees : Nat → Nat)
    (hcb : ∀ h, cb h ≤ reward h + fees h) :
    sumFrom cb 1 HF_BLOCK ≤ modelScheduleSum + sumFrom fees 1 HF_BLOCK :=
  issuance_bound cb fees hcb HF_BLOCK

/-- Attainment: the bound is reached by the history that claims the full
subsidy in every block, so it is the maximum. -/
theorem max_cumulative_pow_subsidy_attained (fees : Nat → Nat) :
    sumFrom (fun h => reward h + fees h) 1 HF_BLOCK = modelScheduleSum + sumFrom fees 1 HF_BLOCK :=
  sumFrom_add reward fees 1 HF_BLOCK

end RltDsc.V2Terms
