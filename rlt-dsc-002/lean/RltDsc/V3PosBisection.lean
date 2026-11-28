/-
RLT-DSC-002 · V3 — Proof-of-stake interest-rate bisection.

Model of the loop in `GetProofOfStakeReward` (src/main.cpp:1057-1076):

    while (lo + CENT <= hi) { mid = (lo + hi) / 2;
                              if (P(mid)) hi = mid; else lo = mid; }
    return hi;          // then min(hi, limit), which is hi itself here

with P(mid) := mid⁴·T_lim > L⁴·T. The model takes `fuel` as an explicit
step budget and proves that 4 (pre-HF) or 6 (post-HF) steps exhaust the loop
for every predicate, so the fuelled model equals the unbounded loop.
CBigNum arithmetic is arbitrary precision, so Nat models it exactly
(correspondence: RLT-DSC-002 §2).
-/
namespace RltDsc.V3

def CENT : Nat := 10000

def bisect : Nat → (Nat → Bool) → Nat → Nat → Nat
  | 0, _, _, hi => hi
  | f + 1, P, lo, hi =>
    if lo + CENT ≤ hi then
      if P ((lo + hi) / 2) then bisect f P lo ((lo + hi) / 2)
      else bisect f P ((lo + hi) / 2) hi
    else hi

/-- `true` when every branch sequence leaves the loop within `f` steps. -/
def exhausts : Nat → Nat → Nat → Bool
  | 0, lo, hi => !(decide (lo + CENT ≤ hi))
  | f + 1, lo, hi =>
    if lo + CENT ≤ hi then exhausts f lo ((lo + hi) / 2) && exhausts f ((lo + hi) / 2) hi
    else true

/-- All possible results, one per branch sequence. -/
def outcomes : Nat → Nat → Nat → List Nat
  | 0, _, hi => [hi]
  | f + 1, lo, hi =>
    if lo + CENT ≤ hi then outcomes f lo ((lo + hi) / 2) ++ outcomes f ((lo + hi) / 2) hi
    else [hi]

/-! ### Termination: extra fuel changes nothing once the loop is exhausted. -/

theorem bisect_stable (P : Nat → Bool) :
    ∀ f lo hi, exhausts f lo hi = true → ∀ g, bisect (f + g) P lo hi = bisect f P lo hi := by
  intro f
  induction f with
  | zero =>
    intro lo hi h g
    simp [exhausts] at h
    cases g with
    | zero => rfl
    | succ g => simp [bisect, show ¬ (lo + CENT ≤ hi) by omega]
  | succ f ih =>
    intro lo hi h g
    rw [show f + 1 + g = (f + g) + 1 by omega]
    simp only [bisect]
    by_cases hc : lo + CENT ≤ hi
    · simp only [exhausts, hc, if_true, Bool.and_eq_true] at h
      simp only [hc, if_true]
      split
      · exact ih _ _ h.1 g
      · exact ih _ _ h.2 g
    · simp [hc]

theorem exhausts_pre : exhausts 4 10000 130000 = true := by decide
theorem exhausts_post : exhausts 6 40000 520000 = true := by decide

/-- The loop needs every one of those steps on some branch (tightness). -/
theorem not_exhausts_pre : exhausts 3 10000 130000 = false := by decide
theorem not_exhausts_post : exhausts 5 40000 520000 = false := by decide

/-! ### Bounds: lo₀ < result ≤ hi₀. -/

theorem bisect_bounds (P : Nat → Bool) :
    ∀ f lo hi, lo < hi → lo < bisect f P lo hi ∧ bisect f P lo hi ≤ hi := by
  intro f
  induction f with
  | zero => intro lo hi h; simp [bisect]; exact h
  | succ f ih =>
    intro lo hi h
    simp only [bisect]
    by_cases hc : lo + CENT ≤ hi
    · simp only [hc, if_true]
      have h1 : lo < (lo + hi) / 2 := by unfold CENT at hc; omega
      have h2 : (lo + hi) / 2 < hi := by omega
      split
      · have := ih lo ((lo + hi) / 2) h1; omega
      · have := ih ((lo + hi) / 2) hi h2; omega
    · simp [hc]; exact h

/-! ### Monotonicity: a weaker predicate never lowers the result. -/

theorem bisect_mono (P Q : Nat → Bool) (hQP : ∀ x, Q x = true → P x = true) :
    ∀ f lo hi, lo < hi → bisect f P lo hi ≤ bisect f Q lo hi := by
  intro f
  induction f with
  | zero => intro lo hi _; simp [bisect]
  | succ f ih =>
    intro lo hi h
    simp only [bisect]
    by_cases hc : lo + CENT ≤ hi
    · simp only [hc, if_true]
      have h1 : lo < (lo + hi) / 2 := by unfold CENT at hc; omega
      have h2 : (lo + hi) / 2 < hi := by omega
      cases hp : P ((lo + hi) / 2) <;> cases hq : Q ((lo + hi) / 2)
      · simp; exact ih _ _ h2
      · have := hQP _ hq; rw [hp] at this; cases this
      · simp
        have a := bisect_bounds P f lo ((lo + hi) / 2) h1
        have b := bisect_bounds Q f ((lo + hi) / 2) hi h2
        omega
      · simp; exact ih _ _ h1
    · simp [hc]

/-! ### Every result lies in the finite outcome list. -/

theorem bisect_mem_outcomes (P : Nat → Bool) :
    ∀ f lo hi, bisect f P lo hi ∈ outcomes f lo hi := by
  intro f
  induction f with
  | zero => intro lo hi; simp [bisect, outcomes]
  | succ f ih =>
    intro lo hi
    simp only [bisect, outcomes]
    by_cases hc : lo + CENT ≤ hi
    · simp only [hc, if_true]
      split
      · exact List.mem_append_left _ (ih _ _)
      · exact List.mem_append_right _ (ih _ _)
    · simp [hc]

theorem outcomes_post_card : (outcomes 6 40000 520000).length = 64 := by decide
theorem outcomes_pre_card : (outcomes 4 10000 130000).length = 16 := by decide
theorem outcomes_post_range :
    (outcomes 6 40000 520000).all (fun x => 47500 ≤ x && x ≤ 520000) = true := by decide
theorem outcomes_pre_range :
    (outcomes 4 10000 130000).all (fun x => 17500 ≤ x && x ≤ 130000) = true := by decide

/-! ### Instantiation with the consensus predicate. -/

/-- P_T(mid) := mid⁴ · T_lim > L⁴ · T  (main.cpp:1072). -/
def pred (L Tlim T : Nat) (mid : Nat) : Bool := decide (L ^ 4 * T < mid ^ 4 * Tlim)

/-- Post-HF rate for target T (any T_lim). -/
def ratePost (Tlim T : Nat) : Nat := bisect 6 (pred 520000 Tlim T) 40000 520000

/-- The 6-step model equals the unbounded loop for every amount of extra fuel. -/
theorem ratePost_is_loop (Tlim T g : Nat) :
    bisect (6 + g) (pred 520000 Tlim T) 40000 520000 = ratePost Tlim T :=
  bisect_stable _ 6 40000 520000 exhausts_post g

/-- Post-HF consensus rate: 47,500 ≤ rate ≤ 520,000 units per coin-year,
i.e. 4.75 %–52 % per coin-year, for every target. -/
theorem ratePost_range (Tlim T : Nat) :
    47500 ≤ ratePost Tlim T ∧ ratePost Tlim T ≤ 520000 := by
  have hm := bisect_mem_outcomes (pred 520000 Tlim T) 6 40000 520000
  have ha := outcomes_post_range
  rw [List.all_eq_true] at ha
  have := ha _ hm
  simp at this
  exact this

/-- Monotone in target: an easier (larger) target never lowers the rate. -/
theorem ratePost_mono (Tlim T T' : Nat) (h : T ≤ T') :
    ratePost Tlim T ≤ ratePost Tlim T' := by
  apply bisect_mono
  · intro x hx
    simp [pred] at hx ⊢
    exact Nat.lt_of_le_of_lt (Nat.mul_le_mul_left _ h) hx
  · decide

end RltDsc.V3
