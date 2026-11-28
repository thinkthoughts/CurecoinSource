/-
RLT-DSC-002 · P1 (PROPOSAL) — the validated registration encoder.

Proposal P1 (branch rlt-dsc-002-proposals, src/wallet.cpp) rejects empty
usernames and any byte outside 0x20–0x7E before encoding, leaving the
encoding itself unchanged. This file proves that the round trip of V1 then
holds for *every* input the proposal accepts, with no side premise.
-/
import RltDsc.V1Registration

namespace RltDsc.P1
open RltDsc.V1

def validByte (b : Nat) : Bool := decide (32 ≤ b) && decide (b ≤ 126)
def accepts (u : List Nat) : Bool := !u.isEmpty && decide (u.length ≤ 64) && u.all validByte

/-- Encoder with the proposal's checks in front (none = rejected). -/
def encodeP1 (u : List Nat) : Option (List (List Nat)) := if accepts u then encode u else none

theorem accepts_no_nul (u : List Nat) (h : accepts u = true) : ∀ b ∈ u, b ≠ 0 := by
  intro b hb
  simp only [accepts, Bool.and_eq_true, decide_eq_true_eq] at h
  have hv := List.all_eq_true.mp h.2 b hb
  simp only [validByte, Bool.and_eq_true, decide_eq_true_eq] at hv
  omega

theorem accepts_len (u : List Nat) (h : accepts u = true) : u.length ≤ 64 := by
  simp only [accepts, Bool.and_eq_true, decide_eq_true_eq] at h
  exact h.1.2

/-- Every accepted username is recovered exactly by the reference decoder. -/
theorem decode_encode_valid (u : List Nat) (h : accepts u = true) :
    (encodeP1 u).map decode = some u := by
  simp only [encodeP1, h, if_true]
  exact decode_encode u (accepts_len u h) (accepts_no_nul u h)

/-- On accepted inputs the proposal's encoding equals the baseline encoding. -/
theorem encodeP1_agrees (u : List Nat) (h : accepts u = true) : encodeP1 u = encode u := by
  simp [encodeP1, h]

/-- Injectivity over the whole accepted domain. -/
theorem encodeP1_injective (u v : List Nat) (hu : accepts u = true) (hv : accepts v = true)
    (h : encodeP1 u = encodeP1 v) : u = v := by
  have a := decode_encode_valid u hu
  have b := decode_encode_valid v hv
  rw [h] at a; rw [a] at b; exact Option.some.inj b

end RltDsc.P1
