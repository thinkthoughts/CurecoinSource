/-
RLT-DSC-002b · H5 — Strict reference decoder aligned with the P1 policy.

P1 (proposal on rlt-dsc-002-proposals, src/wallet.cpp) accepts a username iff
it is non-empty, at most 64 bytes, and every byte lies in 0x20–0x7E.
`RltDsc.V1Perm.decodeStrict` (RLT-DSC-002a) omitted the non-empty condition;
`strict_accepts_empty` records that behaviour, `decodeP1` repairs it.

Domain note: all models use `List Nat`, so bytes are unrestricted naturals.
`decodeP_nat_domain` shows the unrestricted decoder accepts a payload byte of
300; `decodeP1_payload_bytes` shows every list `decodeP1` accepts consists of
genuine bytes (< 256), and names of printable bytes (32–126).
-/
import RltDsc002a.V1Perm

namespace RltDsc.DecodeP1
open RltDsc.V1 RltDsc.V1Perm

def accepts (u : List Nat) : Bool :=
  !u.isEmpty && decide (u.length ≤ 64) && u.all (fun b => decide (32 ≤ b) && decide (b ≤ 126))

def decodeP1 (ps : List (List Nat)) : Option (List Nat) :=
  match decodeP ps with
  | some u => if accepts u then some u else none
  | none => none

/-- Reproduction of H5: the RLT-DSC-002a strict decoder accepts the empty name. -/
theorem strict_accepts_empty : decodeStrict [pad20 prefixA] = some [] := by decide

theorem decodeP1_rejects_empty_registration : decodeP1 [pad20 prefixA] = none := by decide

theorem decodeP1_never_empty (ps : List (List Nat)) : decodeP1 ps ≠ some [] := by
  unfold decodeP1
  split
  · split
    · rename_i h; intro e; cases e; simp [accepts] at h
    · simp
  · simp

theorem accepts_bytes (u : List Nat) (h : accepts u = true) :
    u ≠ [] ∧ u.length ≤ 64 ∧ ∀ b ∈ u, 32 ≤ b ∧ b ≤ 126 := by
  simp only [accepts, Bool.and_eq_true, Bool.not_eq_true', List.isEmpty_eq_false, decide_eq_true_eq] at h
  refine ⟨?_, h.1.2, fun b hb => ?_⟩
  · intro e; subst e; simp at h
  · have := List.all_eq_true.mp h.2 b hb
    simpa only [Bool.and_eq_true, decide_eq_true_eq] using this

theorem decodeP1_sound {ps : List (List Nat)} {u : List Nat} (h : decodeP1 ps = some u) :
    accepts u = true ∧ ∃ e, encode u = some e ∧ e.Perm ps := by
  unfold decodeP1 at h
  split at h
  · rename_i v hv
    split at h
    · rename_i ha; cases h; exact ⟨ha, decodeP_sound hv⟩
    · cases h
  · cases h

theorem decodeP1_complete (u : List Nat) (ha : accepts u = true)
    (e ps : List (List Nat)) (he : encode u = some e) (hp : ps.Perm e) : decodeP1 ps = some u := by
  have hb := accepts_bytes u ha
  unfold decodeP1
  rw [decodeP_complete u hb.2.1 (fun b hm => by have := hb.2.2 b hm; omega) e ps he hp]
  simp [ha]

theorem decodeP1_perm {ps qs : List (List Nat)} (h : ps.Perm qs) : decodeP1 ps = decodeP1 qs := by
  unfold decodeP1; rw [decodeP_perm h]

/-- The unrestricted decoder works over all naturals: it accepts a "byte" 300. -/
theorem decodeP_nat_domain :
    ∃ ps u, decodeP ps = some u ∧ ∃ p ∈ ps, ∃ b ∈ p, 256 ≤ b :=
  ⟨[pad20 (prefixA ++ [300])], [300], by decide, _, List.mem_singleton_self _, 300, by decide, by decide⟩

/-- Everything `decodeP1` accepts is made of genuine bytes. -/
theorem decodeP1_payload_bytes {ps : List (List Nat)} {u : List Nat} (h : decodeP1 ps = some u) :
    ∀ p ∈ ps, ∀ b ∈ p, b < 256 := by
  obtain ⟨ha, e, he, hperm⟩ := decodeP1_sound h
  have hb := accepts_bytes u ha
  intro p hp b hbp
  have hpe : p ∈ e := hperm.mem_iff.mpr hp
  rcases encode_shape u e he with h1 | ⟨_, h4, h3⟩
  · rw [h1] at hpe; simp at hpe; subst hpe
    simp only [pad20, prefixA, List.mem_append, List.mem_cons, List.mem_replicate] at hbp
    rcases hbp with (h | h) | h
    · rcases h with h | h | h | h | h <;> first | omega | simp at h
    · have := hb.2.2 b h; omega
    · omega
  · rw [h3] at hpe
    obtain ⟨i, hi, rfl⟩ := List.mem_map.mp hpe
    have hi' := List.mem_range.mp hi
    simp only [chunkPayload, pad20, prefixI, List.mem_append, List.mem_cons, List.mem_replicate] at hbp
    rcases hbp with (h | h) | h
    · rcases h with h | h | h | h | h <;> first | omega | simp at h
    · unfold chunk at h
      have := hb.2.2 b (List.mem_of_mem_drop (List.mem_of_mem_take h)); omega
    · omega

end RltDsc.DecodeP1
