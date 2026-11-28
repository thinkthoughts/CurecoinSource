/-
RLT-DSC-002 · V4 — Overflow boundary of the PoS subsidy.

`nSubsidy = nRewardCoinYear * nCoinAge * 33 / (365 * 33 + 8)` is evaluated in
signed 64-bit `int64` (src/main.cpp:1082). The product stays in range iff it
is ≤ 2⁶³ − 1. Coin age comes from `CTransaction::GetCoinAge`
(src/main.cpp:2005-2043):

    centSeconds = Σ ⌊vᵢ·Δtᵢ / CENT⌋          (per input, CBigNum)
    coinDays    = ⌊⌊centSeconds·CENT / COIN⌋ / 86400⌋

Here we prove the exact threshold and a sufficient premise stated directly in
terms of the inputs (value × age), which is what an external chain-data check
must discharge.
-/
namespace RltDsc.V4

def INT64_MAX : Nat := 2 ^ 63 - 1
def COIN : Nat := 1000000
def CENT : Nat := 10000
def DAY : Nat := 86400

def thresholdPost : Nat := 537492542940
def thresholdPre  : Nat := 2149970171761

theorem threshold_post_exact :
    520000 * thresholdPost * 33 ≤ INT64_MAX ∧ INT64_MAX < 520000 * (thresholdPost + 1) * 33 := by
  decide

theorem threshold_pre_exact :
    130000 * thresholdPre * 33 ≤ INT64_MAX ∧ INT64_MAX < 130000 * (thresholdPre + 1) * 33 := by
  decide

/-- No overflow for any post-HF rate (≤ 520,000, see V3) and coin age ≤ threshold. -/
theorem no_overflow_post (r A : Nat) (hr : r ≤ 520000) (hA : A ≤ thresholdPost) :
    r * A * 33 ≤ INT64_MAX :=
  Nat.le_trans
    (Nat.mul_le_mul_right 33 (Nat.mul_le_mul hr hA))
    threshold_post_exact.1

theorem no_overflow_pre (r A : Nat) (hr : r ≤ 130000) (hA : A ≤ thresholdPre) :
    r * A * 33 ≤ INT64_MAX :=
  Nat.le_trans
    (Nat.mul_le_mul_right 33 (Nat.mul_le_mul hr hA))
    threshold_pre_exact.1

/-! ### Coin age from inputs -/

def centSeconds : List (Nat × Nat) → Nat
  | [] => 0
  | (v, dt) :: xs => v * dt / CENT + centSeconds xs

def valueAge : List (Nat × Nat) → Nat
  | [] => 0
  | (v, dt) :: xs => v * dt + valueAge xs

def coinDays (ins : List (Nat × Nat)) : Nat := centSeconds ins * CENT / COIN / DAY

theorem centSeconds_le (ins : List (Nat × Nat)) : centSeconds ins * CENT ≤ valueAge ins := by
  induction ins with
  | nil => simp [centSeconds, valueAge]
  | cons x xs ih =>
    obtain ⟨v, dt⟩ := x
    simp only [centSeconds, valueAge, Nat.add_mul]
    have := Nat.div_mul_le_self (v * dt) CENT
    omega

/-- Coin-days never exceed Σ vᵢ·Δtᵢ / (COIN·DAY): the floors only round down. -/
theorem coinDays_le (ins : List (Nat × Nat)) :
    coinDays ins * (COIN * DAY) ≤ valueAge ins := by
  unfold coinDays
  have h1 := centSeconds_le ins
  have h2 := Nat.div_mul_le_self (centSeconds ins * CENT) COIN
  have h3 := Nat.div_mul_le_self (centSeconds ins * CENT / COIN) DAY
  calc centSeconds ins * CENT / COIN / DAY * (COIN * DAY)
      = (centSeconds ins * CENT / COIN / DAY * DAY) * COIN := by
        rw [Nat.mul_comm COIN DAY, ← Nat.mul_assoc]
    _ ≤ (centSeconds ins * CENT / COIN) * COIN := Nat.mul_le_mul_right _ h3
    _ ≤ centSeconds ins * CENT := h2
    _ ≤ valueAge ins := h1

/-- Sufficient premise on raw inputs (base units × seconds): if
Σ vᵢ·Δtᵢ < (threshold + 1)·COIN·DAY then the post-HF subsidy product cannot
overflow, for any rate the bisection can return. -/
theorem no_overflow_from_inputs (r : Nat) (ins : List (Nat × Nat))
    (hr : r ≤ 520000) (hin : valueAge ins < (thresholdPost + 1) * (COIN * DAY)) :
    r * coinDays ins * 33 ≤ INT64_MAX := by
  apply no_overflow_post r _ hr
  have := coinDays_le ins
  have h := Nat.lt_of_le_of_lt this hin
  exact Nat.le_of_lt_succ (Nat.lt_of_mul_lt_mul_right h)

/-- Worked instance: 30,000,000 coins aged 49 years (17,897 days) is inside
the safe region. -/
theorem example_30M_49y : 30000000 * 17897 ≤ thresholdPost := by decide

end RltDsc.V4
