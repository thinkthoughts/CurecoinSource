/-
RLT-DSC-002b · independent statements: the 42 RLT-DSC-002a statements
(RltDscSpec.Statements, unchanged) plus the RLT-DSC-002b headline theorems.
-/
import RltDscSpec.Statements
import RltDsc002b

namespace RltDscGate.S
open RltDsc

def strict_accepts_empty : Prop := V1Perm.decodeStrict [V1.pad20 V1.prefixA] = some []
def decodeP1_rejects_empty_registration : Prop := DecodeP1.decodeP1 [V1.pad20 V1.prefixA] = none
def decodeP1_never_empty : Prop := ∀ (ps : List (List Nat)), DecodeP1.decodeP1 ps ≠ some []
def decodeP1_sound : Prop := ∀ {ps : List (List Nat)} {u : List Nat}, DecodeP1.decodeP1 ps = some u →
  DecodeP1.accepts u = true ∧ ∃ e, V1.encode u = some e ∧ e.Perm ps
def decodeP1_complete : Prop := ∀ (u : List Nat), DecodeP1.accepts u = true →
  ∀ (e ps : List (List Nat)), V1.encode u = some e → ps.Perm e → DecodeP1.decodeP1 ps = some u
def decodeP1_perm : Prop := ∀ {ps qs : List (List Nat)}, ps.Perm qs → DecodeP1.decodeP1 ps = DecodeP1.decodeP1 qs
def accepts_bytes : Prop := ∀ (u : List Nat), DecodeP1.accepts u = true →
  u ≠ [] ∧ u.length ≤ 64 ∧ ∀ b ∈ u, 32 ≤ b ∧ b ≤ 126
def decodeP_nat_domain : Prop := ∃ ps u, V1Perm.decodeP ps = some u ∧ ∃ p ∈ ps, ∃ b ∈ p, 256 ≤ b
def decodeP1_payload_bytes : Prop := ∀ {ps : List (List Nat)} {u : List Nat}, DecodeP1.decodeP1 ps = some u →
  ∀ p ∈ ps, ∀ b ∈ p, b < 256

def abstract_constraints_not_imply_EC1 : Prop :=
  V4Conditions.valueSum V4Interp.witness ≤ V4Conditions.MAX_MONEY ∧
  (∀ x ∈ V4Interp.witness, x.2 ≤ V4Conditions.ASSESS - V4Conditions.GENESIS) ∧ ¬ V4Conditions.EC1 V4Interp.witness
def witness_overflows_at_cap : Prop := V4.INT64_MAX < 520000 * V4.coinDays V4Interp.witness * 33
def EC1_not_necessary : Prop := ∃ (r : Nat) (ins : List (Nat × Nat)), 47500 ≤ r ∧ r ≤ 520000 ∧
  ¬ V4Conditions.EC1 ins ∧ r * V4.coinDays ins * 33 ≤ V4.INT64_MAX

def attained_in_abstract_model : Prop := ∀ (fees : Nat → Nat),
  V2.sumFrom (fun h => V2.reward h + fees h) 1 V2.HF_BLOCK = V2Terms.modelScheduleSum + V2.sumFrom fees 1 V2.HF_BLOCK
def pos_height_strict : Prop := ∀ (cb fees : Nat → Nat), (∀ h, cb h ≤ V2.reward h + fees h) →
  ∀ (h0 : Nat), 1 ≤ h0 ∧ h0 ≤ V2.HF_BLOCK → cb h0 = 0 → 0 < V2.reward h0 + fees h0 →
  V2.sumFrom cb 1 V2.HF_BLOCK < V2Terms.modelScheduleSum + V2.sumFrom fees 1 V2.HF_BLOCK

def genuineTx_iff_decodable : Prop := ∀ (ps : List (List Nat)),
  Classification.genuineTx ps ↔ (DecodeP1.decodeP1 ps).isSome
def genuineTx_outputs_classified : Prop := ∀ (ps : List (List Nat)), Classification.genuineTx ps →
  ∀ p ∈ ps, V5Burn.classify ⟨10000, V5Burn.p2pkh p⟩ = true
def classified_not_genuine : Prop := ∃ ps : List (List Nat),
  (∀ p ∈ ps, V5Burn.classify ⟨10000, V5Burn.p2pkh p⟩ = true) ∧ ¬ Classification.genuineTx ps
def observed_spend_falsifies_A : Prop := ∀ (sp obs : V5Burn.Output → Bool), (∀ o, obs o = true → sp o = true) →
  ∀ (utxo : List V5Burn.Output) (o : V5Burn.Output), o ∈ utxo → V5Burn.classify o = true → obs o = true →
  ¬ Classification.AssumptionA sp utxo
def conditional_supply_inequality : Prop := ∀ (sp : V5Burn.Output → Bool) (utxo : List V5Burn.Output),
  Classification.AssumptionA sp utxo → V5Burn.spendableSum sp utxo ≤ V5Burn.adjusted utxo

end RltDscGate.S

namespace RltDscGate
def links : List (Lean.Name × Lean.Name) := RltDscSpec.links ++
  [(``RltDsc.DecodeP1.strict_accepts_empty, ``S.strict_accepts_empty),
   (``RltDsc.DecodeP1.decodeP1_rejects_empty_registration, ``S.decodeP1_rejects_empty_registration),
   (``RltDsc.DecodeP1.decodeP1_never_empty, ``S.decodeP1_never_empty),
   (``RltDsc.DecodeP1.decodeP1_sound, ``S.decodeP1_sound), (``RltDsc.DecodeP1.decodeP1_complete, ``S.decodeP1_complete),
   (``RltDsc.DecodeP1.decodeP1_perm, ``S.decodeP1_perm), (``RltDsc.DecodeP1.accepts_bytes, ``S.accepts_bytes),
   (``RltDsc.DecodeP1.decodeP_nat_domain, ``S.decodeP_nat_domain),
   (``RltDsc.DecodeP1.decodeP1_payload_bytes, ``S.decodeP1_payload_bytes),
   (``RltDsc.V4Interp.abstract_constraints_not_imply_EC1, ``S.abstract_constraints_not_imply_EC1),
   (``RltDsc.V4Interp.witness_overflows_at_cap, ``S.witness_overflows_at_cap),
   (``RltDsc.V4Interp.EC1_not_necessary, ``S.EC1_not_necessary),
   (``RltDsc.V2Attain.attained_in_abstract_model, ``S.attained_in_abstract_model),
   (``RltDsc.V2Attain.pos_height_strict, ``S.pos_height_strict),
   (``RltDsc.Classification.genuineTx_iff_decodable, ``S.genuineTx_iff_decodable),
   (``RltDsc.Classification.genuineTx_outputs_classified, ``S.genuineTx_outputs_classified),
   (``RltDsc.Classification.classified_not_genuine, ``S.classified_not_genuine),
   (``RltDsc.Classification.observed_spend_falsifies_A, ``S.observed_spend_falsifies_A),
   (``RltDsc.Classification.conditional_supply_inequality, ``S.conditional_supply_inequality)]
end RltDscGate
