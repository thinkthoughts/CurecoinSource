/-
RLT-DSC-002a · F5 — Registration-output accounting.

Distinguishes three supply figures over a UTXO set:
* recorded supply       Σ value of all unspent outputs (correspondence
                        obligation: equals nMoneySupply; RLT-DSC-003 replay);
* registration-output-adjusted supply
                        Σ value of unspent outputs the classifier does not flag;
* total spendable supply Σ value of outputs that someone can actually spend —
                        an abstract predicate, unknowable from chain data alone.

The classifier is a byte predicate on the output (value and script). Its
relation to spendability rests on a cryptographic assumption, stated here as a
hypothesis and never proved.
-/
import RltDsc002a.V1Perm

namespace RltDsc.V5Burn
open RltDsc.V1 RltDsc.V1Perm

structure Output where
  value  : Nat
  script : List Nat

/-- Trailing-zero discipline of the 16 data bytes: after the first NUL, only NULs. -/
def zeroSuffixOK (d : List Nat) : Bool := (d.dropWhile (· != 0)).all (· == 0)

def payloadOK (p : List Nat) : Bool :=
  p.length == 20 && p.getD 0 0 == 67 && p.getD 1 0 == 70 && p.getD 3 0 == 58 &&
  (marker p == 65 || (49 ≤ marker p && marker p ≤ 52)) && zeroSuffixOK (p.drop 4)

def p2pkh (p : List Nat) : List Nat := [0x76, 0xa9, 20] ++ p ++ [0x88, 0xac]

/-- Classifier: exact registration value AND P2PKH template AND well-formed payload. -/
def classify (o : Output) : Bool :=
  o.value == 10000 && o.script.length == 25 &&
  o.script.take 3 == [0x76, 0xa9, 20] && o.script.drop 23 == [0x88, 0xac] &&
  payloadOK ((o.script.drop 3).take 20)

def sumV (l : List Output) : Nat := (l.map Output.value).sum

def recorded (utxo : List Output) : Nat := sumV utxo
def adjusted (utxo : List Output) : Nat := sumV (utxo.filter (fun o => !classify o))
def burned (utxo : List Output) : Nat := sumV (utxo.filter classify)
def spendableSum (sp : Output → Bool) (utxo : List Output) : Nat := sumV (utxo.filter sp)

theorem recorded_split (utxo : List Output) : recorded utxo = adjusted utxo + burned utxo := by
  induction utxo with
  | nil => rfl
  | cons o t ih =>
    simp only [recorded, adjusted, burned, sumV] at *
    cases h : classify o <;> simp [List.filter_cons, h] <;> omega

theorem adjusted_le_recorded (utxo : List Output) : adjusted utxo ≤ recorded utxo := by
  rw [recorded_split]; omega

/-- Core inequality without any assumption: spendable ≤ adjusted + (value of
spendable outputs that were classified, i.e. classifier false positives). -/
theorem spendable_le_adjusted_plus_fp (sp : Output → Bool) (utxo : List Output) :
    spendableSum sp utxo ≤ adjusted utxo + sumV (utxo.filter (fun o => sp o && classify o)) := by
  induction utxo with
  | nil => simp [spendableSum, adjusted, sumV]
  | cons o t ih =>
    simp only [spendableSum, adjusted, sumV] at *
    cases h1 : sp o <;> cases h2 : classify o <;> simp [List.filter_cons, h1, h2] <;> omega

/-- **Assumption A** (cryptographic, unproved): no classified unspent output is
spendable. Under A, spendable supply ≤ adjusted supply ≤ recorded supply. -/
theorem spendable_le_adjusted (sp : Output → Bool) (utxo : List Output)
    (hA : ∀ o ∈ utxo, classify o = true → sp o = false) :
    spendableSum sp utxo ≤ adjusted utxo := by
  have h := spendable_le_adjusted_plus_fp sp utxo
  have : utxo.filter (fun o => sp o && classify o) = [] := by
    rw [List.filter_eq_nil_iff]; intro o ho
    cases hc : classify o
    · simp [hc]
    · simp [hA o ho hc]
  rw [this] at h; simpa [sumV] using h

theorem sumV_classified (l : List Output) (h : ∀ o ∈ l, classify o = true) :
    sumV l = 10000 * l.length := by
  induction l with
  | nil => rfl
  | cons o t ih =>
    have ho := h o (List.mem_cons_self o t)
    simp only [classify, Bool.and_eq_true, beq_iff_eq] at ho
    simp only [sumV, List.map_cons, List.sum_cons, List.length_cons] at *
    rw [ih (fun x hx => h x (List.mem_cons_of_mem o hx)), ho.1.1.1.1]; omega

/-- Error bound without A: each false positive shifts the adjusted figure by
exactly 0.01 CURE (10,000 units), because the classifier requires that value. -/
theorem spendable_error_bound (sp : Output → Bool) (utxo : List Output) :
    spendableSum sp utxo ≤ adjusted utxo +
      10000 * (utxo.filter (fun o => sp o && classify o)).length := by
  have h := spendable_le_adjusted_plus_fp sp utxo
  rw [sumV_classified] at h
  · exact h
  · intro o ho; simp [List.mem_filter] at ho; exact ho.2.2

/-- Without assumption A the inequality spendable ≤ adjusted can fail. -/
theorem assumption_A_needed :
    ∃ (sp : Output → Bool) (utxo : List Output), adjusted utxo < spendableSum sp utxo := by
  refine ⟨fun _ => true, [⟨10000, p2pkh (pad20 (prefixA ++ [97]))⟩], ?_⟩
  decide

/-! ### Completeness on genuine registrations -/

theorem zeroSuffixOK_pad (c : List Nat) (m : Nat) (h : ∀ b ∈ c, b ≠ 0) :
    zeroSuffixOK (c ++ List.replicate m 0) = true := by
  unfold zeroSuffixOK
  have hd : (c ++ List.replicate m 0).dropWhile (· != 0) = List.replicate m 0 := by
    induction c with
    | nil => cases m <;> simp [List.replicate_succ, List.dropWhile_cons]
    | cons a t ih =>
      have ha : (a != 0) = true := by simpa using h a (List.mem_cons_self a t)
      simp only [List.cons_append, List.dropWhile_cons, ha, if_true]
      exact ih (fun b hb => h b (List.mem_cons_of_mem a hb))
  rw [hd]; simp [List.all_eq_true, List.mem_replicate]

theorem take_drop_p2pkh (p : List Nat) (hp : p.length = 20) : ((p2pkh p).drop 3).take 20 = p := by
  simp [p2pkh, List.take_append_eq_append_take, hp]

/-- Every output produced by the wallet's encoder for a NUL-free name of ≤ 64
bytes is classified (no false negatives on genuine registrations). -/
theorem classify_genuine (u : List Nat) (_hlen : u.length ≤ 64) (hnz : ∀ b ∈ u, b ≠ 0)
    (e : List (List Nat)) (he : encode u = some e) :
    ∀ p ∈ e, classify ⟨10000, p2pkh p⟩ = true := by
  intro p hp
  have hl := encode_payload_length u e he p hp
  have hpay : payloadOK p = true := by
    rcases encode_shape u e he with h1 | ⟨_, h4, h3⟩
    · rw [h1] at hp; simp at hp; subst hp
      have hd : (pad20 (prefixA ++ u)).drop 4 = u ++ List.replicate (20 - (4 + u.length)) 0 :=
        drop4_pad20 _ _ (by rfl)
      have hz := zeroSuffixOK_pad u (20 - (4 + u.length)) hnz
      simp only [payloadOK, hd, hz, marker_A, hl]
      simp [pad20, prefixA]
    · rw [h3] at hp
      obtain ⟨i, hi, rfl⟩ := List.mem_map.mp hp
      have hi' := List.mem_range.mp hi
      have hc : ∀ b ∈ chunk u i, b ≠ 0 := fun b hb => by
        unfold chunk at hb; exact hnz b (List.mem_of_mem_drop (List.mem_of_mem_take hb))
      have hd : (chunkPayload u i).drop 4 = chunk u i ++ List.replicate (20 - (4 + (chunk u i).length)) 0 :=
        drop4_pad20 _ _ (by rfl)
      have hz := zeroSuffixOK_pad (chunk u i) (20 - (4 + (chunk u i).length)) hc
      have hm := marker_I i (chunk u i)
      simp only [chunkPayload] at hd hm hl
      simp only [payloadOK, chunkPayload, hd, hz, hm, hl]
      simp [pad20, prefixI]; omega
  simp [classify, p2pkh, hl, take_drop_p2pkh p hl, hpay]

end RltDsc.V5Burn
