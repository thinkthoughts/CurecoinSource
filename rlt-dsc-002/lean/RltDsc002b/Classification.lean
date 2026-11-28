/-
RLT-DSC-002b · H6 — Genuine registration, classifier membership, spendability,
observed spending.

* genuine registration (transaction level): the registration outputs of a
  transaction are a permutation of the encoding of a P1-accepted name —
  `genuineTx`, decidable via `decodeP1` (`genuineTx_iff_decodable`);
* classifier membership (output level): `V5Burn.classify`;
* spendability: an abstract predicate `sp`, unobservable directly;
* observed spending: a chain event `obs`; the modelling premise `hobs`
  (a spend accepted by a valid chain demonstrates spendability) links it to `sp`.

Relations proved: genuine ⇒ every output classified; classified ⇏ genuine;
an observed spend of a classified output falsifies Assumption A (the premise
of the conditional supply inequality) for the UTXO sets containing that
output, and nothing else proved here. Whether such an output was genuine
(then cryptographic assumption A1 failed) or a look-alike (A2) stays open.
-/
import RltDsc002b.DecodeP1
import RltDsc002a.V5Burn

namespace RltDsc.Classification
open RltDsc.V1 RltDsc.V1Perm RltDsc.V5Burn RltDsc.DecodeP1

def genuineTx (ps : List (List Nat)) : Prop :=
  ∃ u, accepts u = true ∧ ∃ e, encode u = some e ∧ ps.Perm e

theorem genuineTx_iff_decodable (ps : List (List Nat)) : genuineTx ps ↔ (decodeP1 ps).isSome := by
  constructor
  · rintro ⟨u, ha, e, he, hp⟩; rw [decodeP1_complete u ha e ps he hp]; rfl
  · intro h
    cases hd : decodeP1 ps with
    | none => rw [hd] at h; cases h
    | some u =>
      obtain ⟨ha, e, he, hp⟩ := decodeP1_sound hd
      exact ⟨u, ha, e, he, hp.symm⟩

theorem genuineTx_outputs_classified (ps : List (List Nat)) (hg : genuineTx ps) :
    ∀ p ∈ ps, classify ⟨10000, p2pkh p⟩ = true := by
  obtain ⟨u, ha, e, he, hp⟩ := hg
  have hb := accepts_bytes u ha
  intro p hps
  exact classify_genuine u hb.2.1 (fun b hm => by have := hb.2.2 b hm; omega) e he p (hp.mem_iff.mp hps)

/-- Classifier membership does not imply a genuine registration: a lone "CF2:"
output is classified, yet no P1-accepted name encodes to it. -/
theorem classified_not_genuine :
    ∃ ps : List (List Nat), (∀ p ∈ ps, classify ⟨10000, p2pkh p⟩ = true) ∧ ¬ genuineTx ps := by
  refine ⟨[pad20 (prefixI 1 ++ [97, 98])], ?_, ?_⟩
  · intro p hp; simp at hp; subst hp; decide
  · rw [genuineTx_iff_decodable]; decide

def AssumptionA (sp : Output → Bool) (utxo : List Output) : Prop :=
  ∀ o ∈ utxo, classify o = true → sp o = false

/-- An observed spend of a classified output in a UTXO set falsifies Assumption A
for that set. -/
theorem observed_spend_falsifies_A (sp obs : Output → Bool) (hobs : ∀ o, obs o = true → sp o = true)
    (utxo : List Output) (o : Output) (ho : o ∈ utxo) (hc : classify o = true) (hs : obs o = true) :
    ¬ AssumptionA sp utxo := by
  intro hA; have := hA o ho hc; rw [hobs o hs] at this; cases this

/-- The conditional inequality (unchanged, premise named). -/
theorem conditional_supply_inequality (sp : Output → Bool) (utxo : List Output)
    (hA : AssumptionA sp utxo) : spendableSum sp utxo ≤ adjusted utxo :=
  spendable_le_adjusted sp utxo hA

/-- The unconditional bound, valid whatever was spent. -/
theorem unconditional_error_bound (sp : Output → Bool) (utxo : List Output) :
    spendableSum sp utxo ≤ adjusted utxo + 10000 * (utxo.filter (fun o => sp o && classify o)).length :=
  spendable_error_bound sp utxo

end RltDsc.Classification
