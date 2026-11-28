/-
RLT-DSC-002 · V2 — Proof-of-work subsidy schedule and reachable emission.

`reward` is the integer table produced by `GetProofOfWorkReward`
(src/main.cpp:958-1039) with fees = 0. The C++ writes most brackets as
`double` literals times `COIN`; that each one truncates to the integer used
here is implementation correspondence (RLT-DSC-001 compiled harness,
results/pow_reward.txt), outside these theorems.
-/
namespace RltDsc.V2

def COIN : Nat := 1000000
def INTERVAL : Nat := 210240
def HF_BLOCK : Nat := 257322

/-- Bracket values from height 210240·k (k = 0..23), as integers. -/
def table : List Nat :=
  [13000000, 6500000, 3250000, 1625000, 812500, 406250, 203125, 101562,
   50781, 25390, 12695, 6347, 3173, 1586, 793, 396, 198, 99, 49, 24, 12, 6, 3, 1]

def reward (h : Nat) : Nat :=
  if h = 1 then 23226285 * COIN
  else table.getD (h / INTERVAL) 1

/-- Every halving step is the floor of half the previous value. -/
theorem table_length : table.length = 24 := by decide

theorem table_floor_half :
    ∀ i, i < 23 → table.getD (i + 1) 0 = table.getD i 0 / 2 := by
  decide

/-- Tail: from bracket 23 onward (h ≥ 4,835,520) the subsidy is 1 unit forever. -/
theorem reward_tail (h : Nat) (hh : 23 * INTERVAL ≤ h) : reward h = 1 := by
  unfold reward
  have h1 : h ≠ 1 := by simp [INTERVAL] at hh; omega
  simp only [h1, if_false]
  by_cases hlt : h / INTERVAL < 24
  · have : h / INTERVAL = 23 := by
      have := (Nat.le_div_iff_mul_le (by decide : 0 < INTERVAL)).mpr (by omega : 23 * INTERVAL ≤ h)
      omega
    rw [this]; decide
  · have hge : table.length ≤ h / INTERVAL := by rw [table_length]; omega
    simp [List.getD, List.getElem?_eq_none hge]

/-! ### Summation over height intervals -/

def sumFrom (f : Nat → Nat) (a : Nat) : Nat → Nat
  | 0 => 0
  | n + 1 => sumFrom f a n + f (a + n)

theorem sumFrom_const (f : Nat → Nat) (a c : Nat) :
    ∀ n, (∀ i, i < n → f (a + i) = c) → sumFrom f a n = n * c := by
  intro n
  induction n with
  | zero => intro _; simp [sumFrom]
  | succ k ih =>
    intro h
    simp only [sumFrom]
    rw [ih (fun i hi => h i (by omega)), h k (by omega), Nat.succ_mul]

theorem sumFrom_split (f : Nat → Nat) (a m : Nat) :
    ∀ n, sumFrom f a (m + n) = sumFrom f a m + sumFrom f (a + m) n := by
  intro n
  induction n with
  | zero => simp [sumFrom]
  | succ k ih =>
    rw [show m + (k + 1) = (m + k) + 1 by omega]
    simp only [sumFrom]
    rw [ih, Nat.add_assoc, Nat.add_assoc]

theorem reward_bracket0 (i : Nat) (hi : i < INTERVAL - 2) : reward (2 + i) = 13 * COIN := by
  unfold reward
  have : (2 + i) / INTERVAL = 0 := Nat.div_eq_of_lt (by simp [INTERVAL] at hi ⊢; omega)
  simp [show 2 + i ≠ 1 by omega, this]; decide

theorem reward_bracket1 (i : Nat) (hi : i < HF_BLOCK - INTERVAL + 1) :
    reward (INTERVAL + i) = 13 * COIN / 2 := by
  unfold reward
  have : (INTERVAL + i) / INTERVAL = 1 := by
    simp [INTERVAL, HF_BLOCK] at hi ⊢; omega
  simp [show INTERVAL + i ≠ 1 by simp [INTERVAL]; omega, this]; decide

/-- Reachable PoW subsidy: total over heights 1..HF_BLOCK (PoW blocks above
HF_BLOCK are rejected, main.cpp:2255) is 26,265,418,500,000 units
(26,265,418.5 CURE). -/
theorem reachable_pow_subsidy :
    sumFrom reward 1 HF_BLOCK = 26265418500000 := by
  have e : HF_BLOCK = 1 + ((INTERVAL - 2) + (HF_BLOCK - INTERVAL + 1)) := by decide
  rw [e, sumFrom_split, sumFrom_split]
  rw [sumFrom_const reward (1 + 1) (13 * COIN) (INTERVAL - 2) (fun i hi => by
        rw [show 1 + 1 + i = 2 + i by omega]; exact reward_bracket0 i hi)]
  rw [sumFrom_const reward (1 + 1 + (INTERVAL - 2)) (13 * COIN / 2) (HF_BLOCK - INTERVAL + 1)
        (fun i hi => by
          rw [show 1 + 1 + (INTERVAL - 2) + i = INTERVAL + i by unfold INTERVAL; omega]
          exact reward_bracket1 i hi)]
  decide

/-- Premine share of the reachable PoW subsidy, as an exact inequality pair:
88.42 % < share < 88.43 %. -/
theorem premine_share :
    8842 * 26265418500000 < 10000 * (23226285 * COIN) ∧
    10000 * (23226285 * COIN) < 8843 * 26265418500000 := by decide

/-- Coinbase bound (main.cpp:1738): a block's coinbase value is at most
reward + fees; so cumulative PoW issuance net of reclaimed fees is bounded by
the subsidy sum. -/
theorem issuance_bound (cb fees : Nat → Nat) (hcb : ∀ h, cb h ≤ reward h + fees h) :
    ∀ n, sumFrom cb 1 n ≤ sumFrom reward 1 n + sumFrom fees 1 n := by
  intro n
  induction n with
  | zero => simp [sumFrom]
  | succ k ih => simp only [sumFrom]; have := hcb (1 + k); omega

end RltDsc.V2
