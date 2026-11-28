/-
RLT-DSC-002a · F4 — Registered external chain conditions for V4.

V4 (`no_overflow_from_inputs`) needs a premise about chain data. This module
registers the exact conditions, separates the consensus-enforced part from
the external part, and proves that the consensus-enforced part alone no
longer discharges the premise at the assessment date. It corrects the
unconditional "unreachable" wording of RLT-DSC-002 (see RLT-DSC-002a errata E4).

Units: values in base units (COIN = 10⁶ per CURE), times in seconds.
-/
import RltDsc.V4Overflow

namespace RltDsc.V4Conditions
open RltDsc.V4

/-- Bound B on Σ vᵢ·Δtᵢ (base-unit·seconds) from V4: B = (threshold + 1)·COIN·DAY. -/
def B : Nat := (thresholdPost + 1) * (COIN * DAY)

/-- **EC1** (per coinstake, the exact premise of V4): the coinstake's counted
inputs satisfy Σ vᵢ·Δtᵢ < B. Checkable for history by read-only replay. -/
def EC1 (ins : List (Nat × Nat)) : Prop := valueAge ins < B

theorem safe_of_EC1 (r : Nat) (ins : List (Nat × Nat)) (hr : r ≤ 520000) (h : EC1 ins) :
    r * coinDays ins * 33 ≤ INT64_MAX := no_overflow_from_inputs r ins hr h

def valueSum : List (Nat × Nat) → Nat
  | [] => 0
  | (v, _) :: xs => v + valueSum xs

theorem valueAge_le (ins : List (Nat × Nat)) (T : Nat) (hT : ∀ x ∈ ins, x.2 ≤ T) :
    valueAge ins ≤ valueSum ins * T := by
  induction ins with
  | nil => simp [valueAge, valueSum]
  | cons x xs ih =>
    obtain ⟨v, dt⟩ := x
    simp only [valueAge, valueSum, Nat.add_mul]
    have h1 : dt ≤ T := hT (v, dt) (List.mem_cons_self _ _)
    have h2 := ih (fun y hy => hT y (List.mem_cons_of_mem _ hy))
    have h3 : v * dt ≤ v * T := Nat.mul_le_mul_left v h1
    omega

/-- **EC2** (sufficient, global): a value bound S for any coinstake's inputs and
an age bound T for its inputs, with S·T < B. -/
theorem EC1_of_EC2 (ins : List (Nat × Nat)) (S T : Nat)
    (hS : valueSum ins ≤ S) (hT : ∀ x ∈ ins, x.2 ≤ T) (hST : S * T < B) : EC1 ins := by
  unfold EC1
  have := valueAge_le ins T hT
  have : valueSum ins * T ≤ S * T := Nat.mul_le_mul_right T hS
  omega

/-- Consensus-enforced value bound: MoneyRange(nValueIn) (main.cpp:1456) caps a
transaction's input value at MAX_MONEY = 156·10¹⁴ base units. -/
def MAX_MONEY : Nat := 156000000 * COIN
/-- Genesis time `nChainStartTime` (main.cpp:58). -/
def GENESIS : Nat := 1398151422
/-- Assessment instant 2026-11-28T00:00:00Z. -/
def ASSESS : Nat := 1795824000

/-- With only the consensus-enforced bound S = MAX_MONEY, EC2 holds for age
bounds up to 297,688,177 s (≈ 3,445.5 days), i.e. until about 2023-09-27. -/
theorem maxmoney_horizon :
    MAX_MONEY * 297688177 < B ∧ B ≤ MAX_MONEY * 297688178 := by decide

/-- At the assessment date the consensus-enforced constraints alone admit a
coinstake violating EC1: one input of MAX_MONEY aged since genesis. Hence V4's
premise must be discharged by chain data (correction of RLT-DSC-002 wording). -/
theorem consensus_bounds_insufficient_at_assessment :
    ∃ ins : List (Nat × Nat), valueSum ins ≤ MAX_MONEY ∧
      (∀ x ∈ ins, x.2 ≤ ASSESS - GENESIS) ∧ ¬ EC1 ins :=
  ⟨[(MAX_MONEY, ASSESS - GENESIS)], by simp [valueSum],
   by intro x hx; simp at hx; subst hx; simp,
   by unfold EC1; decide⟩

/-- Conditional horizons for a hypothetical supply bound S (external figures):
S = 30,000,000 CURE keeps EC2 for ages ≤ 1,547,978,523 s (≈ 49.05 years);
S = 23,226,285 CURE (the premine amount) for ≤ 1,999,431,063 s (≈ 63.4 years). -/
theorem horizon_30M : 30000000 * COIN * 1547978523 < B ∧ B ≤ 30000000 * COIN * 1547978524 := by decide
theorem horizon_premine : 23226285 * COIN * 1999431063 < B ∧ B ≤ 23226285 * COIN * 1999431064 := by decide

end RltDsc.V4Conditions
