/-
RLT-DSC-002a · F1 — Permutation-invariant registration decoder.

`decodeP` is the RLT-DSC **reference decoder** specification. It is an
independent specification for comparison with Research Core's deployed
decoder, which lies outside this repository and is unverified here.

Design:
1. Marker of a payload = byte 2 ("A" = 65 single form, "1".."4" = 49..52).
2. Canonical ordering: chunk i is the unique payload whose marker is 49 + i
   (selected by `filter`, so the input order is irrelevant).
3. Fail closed: the decoded candidate is re-encoded and accepted only if the
   re-encoding is a permutation of the input. This single check rejects
   duplicate indices, missing indices, unknown markers, malformed prefixes,
   non-zero padding, wrong lengths and extra outputs.
-/
import RltDsc.V1Registration

namespace RltDsc.V1Perm
open RltDsc.V1

def marker (p : List Nat) : Nat := p.getD 2 0
def payloadData (p : List Nat) : List Nat := stripZeros (p.drop 4)

/-- The payload carrying marker `m`, when exactly one payload carries it. -/
def pick (ps : List (List Nat)) (m : Nat) : Option (List Nat) :=
  match ps.filter (fun p => marker p == m) with
  | [p] => some (payloadData p)
  | _ => none

def candidate (ps : List (List Nat)) : Option (List Nat) :=
  if ps.length = 1 then pick ps 65
  else ((List.range ps.length).mapM (fun i => pick ps (49 + i))).map List.flatten

/-- Reference decoder: order-independent and fail-closed. -/
def decodeP (ps : List (List Nat)) : Option (List Nat) :=
  match candidate ps with
  | none => none
  | some u =>
    match encode u with
    | none => none
    | some e => if e.Perm ps then some u else none

/-! ### Permutation invariance (for every input list) -/

theorem pick_perm {ps qs : List (List Nat)} (h : ps.Perm qs) (m : Nat) :
    pick ps m = pick qs m := by
  unfold pick
  have hf := h.filter (fun p => marker p == m)
  generalize ps.filter (fun p => marker p == m) = A at hf
  generalize qs.filter (fun p => marker p == m) = B at hf
  have hl := hf.length_eq
  match A, B, hl, hf with
  | [], [], _, _ => rfl
  | [a], B, _, hf' => rw [List.perm_singleton.mp hf'.symm]
  | a :: b :: t, [], hl, _ => simp at hl
  | a :: b :: t, [c], hl, _ => simp at hl
  | a :: b :: t, c :: d :: s, _, _ => rfl
  | [], _ :: _, hl, _ => simp at hl

theorem decodeP_perm {ps qs : List (List Nat)} (h : ps.Perm qs) : decodeP ps = decodeP qs := by
  have hc : candidate ps = candidate qs := by
    unfold candidate
    rw [h.length_eq]
    have : (fun i => pick ps (49 + i)) = (fun i => pick qs (49 + i)) := funext fun i => pick_perm h _
    rw [this, pick_perm h]
  unfold decodeP
  rw [hc]
  split
  · rfl
  · split
    · rfl
    · rename_i e _
      by_cases h1 : e.Perm ps
      · have h2 : e.Perm qs := h1.trans h
        simp [h1, h2]
      · have h2 : ¬ e.Perm qs := fun h2 => h1 (h2.trans h.symm)
        simp [h1, h2]

/-! ### Soundness: anything accepted is exactly a reordering of a genuine encoding -/

theorem decodeP_sound {ps : List (List Nat)} {u : List Nat} (h : decodeP ps = some u) :
    ∃ e, encode u = some e ∧ e.Perm ps := by
  unfold decodeP at h
  split at h
  · cases h
  · rename_i v _
    split at h
    · cases h
    · rename_i e he
      split at h
      · rename_i hp; cases h; exact ⟨e, he, hp⟩
      · cases h

/-! ### Completeness on the canonical order, then on every permutation -/

theorem filter_range_beq (k i : Nat) :
    (List.range k).filter (fun j => j == i) = if i < k then [i] else [] := by
  induction k with
  | zero => simp
  | succ k ih =>
    rw [List.range_succ, List.filter_append, ih]
    by_cases hik : i < k
    · have : ¬ (k = i) := by omega
      simp [hik, this, show i < k + 1 by omega]
    · by_cases hk : i = k
      · subst hk; simp
      · have : ¬ (k = i) := by omega
        simp [hik, this, show ¬ i < k + 1 by omega]

theorem marker_A (c : List Nat) : marker (pad20 (prefixA ++ c)) = 65 := by
  simp [marker, pad20, prefixA]

theorem marker_I (i : Nat) (c : List Nat) : marker (pad20 (prefixI i ++ c)) = 49 + i := by
  simp [marker, pad20, prefixI]

theorem payloadData_A (c : List Nat) (h : ∀ b ∈ c, b ≠ 0) : payloadData (pad20 (prefixA ++ c)) = c := by
  unfold payloadData; rw [drop4_pad20 _ _ (by rfl), stripZeros_pad _ _ h]

theorem payloadData_I (i : Nat) (c : List Nat) (h : ∀ b ∈ c, b ≠ 0) :
    payloadData (pad20 (prefixI i ++ c)) = c := by
  unfold payloadData; rw [drop4_pad20 _ _ (by rfl), stripZeros_pad _ _ h]

def chunkPayload (u : List Nat) (i : Nat) : List Nat := pad20 (prefixI i ++ chunk u i)

theorem filter_multi (u : List Nat) (k i : Nat) :
    ((List.range k).map (chunkPayload u)).filter (fun p => marker p == 49 + i) =
      if i < k then [chunkPayload u i] else [] := by
  rw [List.filter_map]
  have : ((fun p => marker p == 49 + i) ∘ chunkPayload u) = (fun j => j == i) := by
    funext j; simp only [Function.comp, chunkPayload, marker_I]
    exact Bool.eq_iff_iff.mpr (by simp)
  rw [this, filter_range_beq]
  split <;> simp

theorem mapM_some {l : List Nat} {g : Nat → Option (List Nat)} {f : Nat → List Nat}
    (h : ∀ i ∈ l, g i = some (f i)) : l.mapM g = some (l.map f) := by
  induction l with
  | nil => rfl
  | cons a t ih =>
    simp only [List.mapM_cons, List.map_cons]
    rw [h a (List.mem_cons_self a t), ih (fun i hi => h i (List.mem_cons_of_mem a hi))]
    rfl

theorem filter_ff (l : List Nat) : l.filter (fun _ => false) = [] := by
  induction l <;> simp_all [List.filter_cons]

theorem decodeP_canonical (u : List Nat) (hlen : u.length ≤ 64) (hnz : ∀ b ∈ u, b ≠ 0)
    (e : List (List Nat)) (he : encode u = some e) : decodeP e = some u := by
  have hc : candidate e = some u := by
    unfold encode at he
    split at he
    · cases he
    · split at he
      · rename_i h16
        cases he
        simp only [candidate, List.length_singleton, if_true, pick, List.filter_cons, marker_A,
          beq_self_eq_true, if_true, List.filter_nil]
        rw [payloadData_A u hnz]
      · rename_i h64 h16
        cases he
        have hk : 2 ≤ nChunks u.length := by unfold nChunks; omega
        have hmap : (List.range (nChunks u.length)).map (fun i => pad20 (prefixI i ++ chunk u i))
            = (List.range (nChunks u.length)).map (chunkPayload u) := rfl
        rw [hmap]
        unfold candidate
        rw [List.length_map, List.length_range, if_neg (by omega)]
        have hm : (List.range (nChunks u.length)).mapM
            (fun i => pick ((List.range (nChunks u.length)).map (chunkPayload u)) (49 + i)) =
            some ((List.range (nChunks u.length)).map (chunk u)) := by
          apply mapM_some
          intro i hi
          have hi' := List.mem_range.mp hi
          unfold pick
          rw [filter_multi, if_pos hi']
          simp only [chunkPayload]
          rw [payloadData_I i (chunk u i) (fun b hb => by
            unfold chunk at hb; exact hnz b (List.mem_of_mem_drop (List.mem_of_mem_take hb)))]
        rw [hm]
        simp only [Option.map_some']
        rw [flatten_chunks _ u (by unfold nChunks; omega)]
  unfold decodeP
  rw [hc]
  simp only [he, List.Perm.refl, if_true]

/-- Completeness: every reordering of a genuine encoding decodes to the username. -/
theorem decodeP_complete (u : List Nat) (hlen : u.length ≤ 64) (hnz : ∀ b ∈ u, b ≠ 0)
    (e ps : List (List Nat)) (he : encode u = some e) (hp : ps.Perm e) : decodeP ps = some u := by
  rw [decodeP_perm hp]; exact decodeP_canonical u hlen hnz e he

/-! ### Rejection theorems (fail-closed behaviour) -/

theorem encode_shape (u : List Nat) (e : List (List Nat)) (he : encode u = some e) :
    (e = [pad20 (prefixA ++ u)]) ∨
    (2 ≤ e.length ∧ e.length ≤ 4 ∧ e = (List.range e.length).map (chunkPayload u)) := by
  unfold encode at he
  split at he
  · cases he
  · split at he
    · cases he; exact Or.inl rfl
    · rename_i h64 h16
      cases he
      right
      simp only [List.length_map, List.length_range]
      refine ⟨by unfold nChunks; omega, by unfold nChunks; omega, rfl⟩

/-- Unknown marker: any payload whose marker is outside {A, 1, 2, 3, 4} is rejected. -/
theorem reject_bad_marker (ps : List (List Nat)) (p : List Nat) (hp : p ∈ ps)
    (hm : marker p ≠ 65 ∧ ¬ (49 ≤ marker p ∧ marker p ≤ 52)) : decodeP ps = none := by
  cases hd : decodeP ps with
  | none => rfl
  | some u =>
    obtain ⟨e, he, hperm⟩ := decodeP_sound hd
    have hpe : p ∈ e := (hperm.mem_iff).mpr hp
    rcases encode_shape u e he with h1 | ⟨_, h4, h3⟩
    · rw [h1] at hpe; simp at hpe; rw [hpe, marker_A] at hm; exact absurd rfl hm.1
    · rw [h3] at hpe
      obtain ⟨i, hi, rfl⟩ := List.mem_map.mp hpe
      have := List.mem_range.mp hi
      simp only [chunkPayload, marker_I] at hm; omega

/-- Wrong length: any payload of length other than 20 is rejected. -/
theorem reject_bad_length (ps : List (List Nat)) (p : List Nat) (hp : p ∈ ps)
    (hl : p.length ≠ 20) : decodeP ps = none := by
  cases hd : decodeP ps with
  | none => rfl
  | some u =>
    obtain ⟨e, he, hperm⟩ := decodeP_sound hd
    exact absurd (encode_payload_length u e he p ((hperm.mem_iff).mpr hp)) hl

theorem filter_len_le_one (u : List Nat) (e : List (List Nat)) (he : encode u = some e) (m : Nat) :
    (e.filter (fun p => marker p == m)).length ≤ 1 := by
  rcases encode_shape u e he with h1 | ⟨_, _, h3⟩
  · rw [h1]; simp only [List.filter_cons, List.filter_nil]; split <;> simp
  · rw [h3]
    by_cases hm : 49 ≤ m
    · have := filter_multi u e.length (m - 49)
      rw [show 49 + (m - 49) = m by omega] at this
      rw [this]; split <;> simp
    · rw [List.filter_map]
      have : ((fun p => marker p == m) ∘ chunkPayload u) = (fun _ => false) := by
        funext j; simp [Function.comp, chunkPayload, marker_I]; omega
      rw [this, filter_ff]; simp

/-- Duplicate index: two payloads carrying the same marker are rejected. -/
theorem reject_duplicate (ps : List (List Nat)) (m : Nat)
    (hdup : 2 ≤ (ps.filter (fun p => marker p == m)).length) : decodeP ps = none := by
  cases hd : decodeP ps with
  | none => rfl
  | some u =>
    obtain ⟨e, he, hperm⟩ := decodeP_sound hd
    have hl := (hperm.filter (fun p => marker p == m)).length_eq
    have := filter_len_le_one u e he m
    omega

/-- Missing index: a multi-output list lacking marker 49 + i for some i < length is rejected. -/
theorem reject_missing (ps : List (List Nat)) (i : Nat) (hlen : 2 ≤ ps.length) (hi : i < ps.length)
    (hmiss : ∀ p ∈ ps, marker p ≠ 49 + i) : decodeP ps = none := by
  cases hd : decodeP ps with
  | none => rfl
  | some u =>
    obtain ⟨e, he, hperm⟩ := decodeP_sound hd
    have hel := hperm.length_eq
    rcases encode_shape u e he with h1 | ⟨_, _, h3⟩
    · rw [h1] at hel; simp at hel; omega
    · have hmem : chunkPayload u i ∈ e := by
        rw [h3]; exact List.mem_map.mpr ⟨i, List.mem_range.mpr (by omega), rfl⟩
      have := hmiss _ ((hperm.mem_iff).mp hmem)
      simp [chunkPayload, marker_I] at this

/-- The single-output marker "A" inside a multi-output list is rejected. -/
theorem reject_A_in_multi (ps : List (List Nat)) (p : List Nat) (hlen : 2 ≤ ps.length)
    (hp : p ∈ ps) (hA : marker p = 65) : decodeP ps = none := by
  cases hd : decodeP ps with
  | none => rfl
  | some u =>
    obtain ⟨e, he, hperm⟩ := decodeP_sound hd
    have hel := hperm.length_eq
    rcases encode_shape u e he with h1 | ⟨_, h4, h3⟩
    · rw [h1] at hel; simp at hel; omega
    · have hpe : p ∈ e := (hperm.mem_iff).mpr hp
      rw [h3] at hpe
      obtain ⟨j, hj, rfl⟩ := List.mem_map.mp hpe
      have := List.mem_range.mp hj
      simp only [chunkPayload, marker_I] at hA; omega

/-- Empty input is rejected. -/
theorem reject_empty : decodeP [] = none := by decide

end RltDsc.V1Perm

namespace RltDsc.V1Perm
open RltDsc.V1

/-! ### Strict reference decoder (printable-ASCII names, the P1 domain)

`decodeP` accepts exactly the image of the *baseline* encoder, which includes
names containing NUL or other non-printable bytes. `decodeStrict` additionally
requires every name byte in 0x20–0x7E. -/

def printable (u : List Nat) : Bool := u.all (fun b => decide (32 ≤ b) && decide (b ≤ 126))

def decodeStrict (ps : List (List Nat)) : Option (List Nat) :=
  match decodeP ps with
  | some u => if printable u then some u else none
  | none => none

theorem decodeStrict_sound {ps : List (List Nat)} {u : List Nat} (h : decodeStrict ps = some u) :
    printable u = true ∧ ∃ e, encode u = some e ∧ e.Perm ps := by
  unfold decodeStrict at h
  split at h
  · rename_i v hv
    split at h
    · rename_i hp; cases h; exact ⟨hp, decodeP_sound hv⟩
    · cases h
  · cases h

theorem printable_no_nul (u : List Nat) (h : printable u = true) : ∀ b ∈ u, b ≠ 0 := by
  intro b hb
  have := List.all_eq_true.mp h b hb
  simp only [Bool.and_eq_true, decide_eq_true_eq] at this
  omega

theorem decodeStrict_complete (u : List Nat) (hlen : u.length ≤ 64) (hpr : printable u = true)
    (e ps : List (List Nat)) (he : encode u = some e) (hp : ps.Perm e) : decodeStrict ps = some u := by
  unfold decodeStrict
  rw [decodeP_complete u hlen (printable_no_nul u hpr) e ps he hp]
  simp [hpr]

end RltDsc.V1Perm
