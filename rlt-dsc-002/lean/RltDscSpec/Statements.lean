/-
RLT-DSC-002a · F3 — Independent specification statements.

Each `def S.<name> : Prop` below restates, by hand and separately from the
library source, the exact proposition a registered theorem must prove. The
gate (RltDscSpec/Gate.lean) requires the library theorem's elaborated type to
be *syntactically equal* (Lean `Expr` equality, binder names aside) to the
elaborated statement here. Editing a theorem's statement in the library
without a matching, reviewed edit here makes the gate fail.
-/
import RltDsc
import RltDsc002a

namespace RltDscSpec.S
open RltDsc

-- V1
def decode_encode : Prop := ∀ (u : List Nat), u.length ≤ 64 → (∀ b ∈ u, b ≠ 0) →
  (V1.encode u).map V1.decode = some u
def encode_injective : Prop := ∀ (u v : List Nat), u.length ≤ 64 → v.length ≤ 64 →
  (∀ b ∈ u, b ≠ 0) → (∀ b ∈ v, b ≠ 0) → V1.encode u = V1.encode v → u = v
def encode_count : Prop := ∀ (u : List Nat), u.length ≤ 64 →
  ∃ ps, V1.encode u = some ps ∧
    ps.length = (if u.length ≤ 16 then 1 else V1.nChunks u.length) ∧ 1 ≤ ps.length ∧ ps.length ≤ 4
def encode_payload_length : Prop := ∀ (u : List Nat) (ps : List (List Nat)),
  V1.encode u = some ps → ∀ p ∈ ps, p.length = 20
def encode_reject : Prop := ∀ (u : List Nat), 64 < u.length → V1.encode u = none

-- V2
def reachable_pow_subsidy : Prop := V2.sumFrom V2.reward 1 V2.HF_BLOCK = 26265418500000
def table_floor_half : Prop := ∀ i, i < 23 → V2.table.getD (i + 1) 0 = V2.table.getD i 0 / 2
def reward_tail : Prop := ∀ (h : Nat), 23 * V2.INTERVAL ≤ h → V2.reward h = 1
def issuance_bound : Prop := ∀ (cb fees : Nat → Nat), (∀ h, cb h ≤ V2.reward h + fees h) →
  ∀ n, V2.sumFrom cb 1 n ≤ V2.sumFrom V2.reward 1 n + V2.sumFrom fees 1 n

-- V3
def ratePost_range : Prop := ∀ (Tlim T : Nat), 47500 ≤ V3.ratePost Tlim T ∧ V3.ratePost Tlim T ≤ 520000
def ratePost_mono : Prop := ∀ (Tlim T T' : Nat), T ≤ T' → V3.ratePost Tlim T ≤ V3.ratePost Tlim T'
def ratePost_is_loop : Prop := ∀ (Tlim T g : Nat),
  V3.bisect (6 + g) (V3.pred 520000 Tlim T) 40000 520000 = V3.ratePost Tlim T
def bisect_bounds : Prop := ∀ (P : Nat → Bool) (f lo hi : Nat), lo < hi →
  lo < V3.bisect f P lo hi ∧ V3.bisect f P lo hi ≤ hi
def bisect_mono : Prop := ∀ (P Q : Nat → Bool), (∀ x, Q x = true → P x = true) →
  ∀ f lo hi, lo < hi → V3.bisect f P lo hi ≤ V3.bisect f Q lo hi

-- V4
def threshold_post_exact : Prop :=
  520000 * V4.thresholdPost * 33 ≤ V4.INT64_MAX ∧ V4.INT64_MAX < 520000 * (V4.thresholdPost + 1) * 33
def coinDays_le : Prop := ∀ (ins : List (Nat × Nat)), V4.coinDays ins * (V4.COIN * V4.DAY) ≤ V4.valueAge ins
def no_overflow_from_inputs : Prop := ∀ (r : Nat) (ins : List (Nat × Nat)), r ≤ 520000 →
  V4.valueAge ins < (V4.thresholdPost + 1) * (V4.COIN * V4.DAY) → r * V4.coinDays ins * 33 ≤ V4.INT64_MAX

-- V5
def supply_telescopes : Prop := ∀ (s0 : Int) (bs : List V5.Block),
  V5.supply s0 bs = s0 + (bs.map fun b => b.mint - b.fees).sum
def pos_fees_destroyed : Prop := ∀ (b : V5.Block), b.coinbaseOut = 0 →
  b.valueOut - b.valueIn = b.stakeReward - b.fees
def pow_delta_bound : Prop := ∀ (b : V5.Block) (subsidy : Int), b.coinstake = none →
  b.coinbaseOut ≤ subsidy + b.fees → b.valueOut - b.valueIn ≤ subsidy

-- F1
def decodeP_perm : Prop := ∀ {ps qs : List (List Nat)}, ps.Perm qs → V1Perm.decodeP ps = V1Perm.decodeP qs
def decodeP_sound : Prop := ∀ {ps : List (List Nat)} {u : List Nat}, V1Perm.decodeP ps = some u →
  ∃ e, V1.encode u = some e ∧ e.Perm ps
def decodeP_complete : Prop := ∀ (u : List Nat), u.length ≤ 64 → (∀ b ∈ u, b ≠ 0) →
  ∀ (e ps : List (List Nat)), V1.encode u = some e → ps.Perm e → V1Perm.decodeP ps = some u
def reject_duplicate : Prop := ∀ (ps : List (List Nat)) (m : Nat),
  2 ≤ (ps.filter (fun p => V1Perm.marker p == m)).length → V1Perm.decodeP ps = none
def reject_missing : Prop := ∀ (ps : List (List Nat)) (i : Nat), 2 ≤ ps.length → i < ps.length →
  (∀ p ∈ ps, V1Perm.marker p ≠ 49 + i) → V1Perm.decodeP ps = none
def reject_bad_marker : Prop := ∀ (ps : List (List Nat)) (p : List Nat), p ∈ ps →
  (V1Perm.marker p ≠ 65 ∧ ¬ (49 ≤ V1Perm.marker p ∧ V1Perm.marker p ≤ 52)) → V1Perm.decodeP ps = none
def reject_bad_length : Prop := ∀ (ps : List (List Nat)) (p : List Nat), p ∈ ps → p.length ≠ 20 →
  V1Perm.decodeP ps = none
def reject_A_in_multi : Prop := ∀ (ps : List (List Nat)) (p : List Nat), 2 ≤ ps.length → p ∈ ps →
  V1Perm.marker p = 65 → V1Perm.decodeP ps = none
def decodeStrict_sound : Prop := ∀ {ps : List (List Nat)} {u : List Nat}, V1Perm.decodeStrict ps = some u →
  V1Perm.printable u = true ∧ ∃ e, V1.encode u = some e ∧ e.Perm ps
def decodeStrict_complete : Prop := ∀ (u : List Nat), u.length ≤ 64 → V1Perm.printable u = true →
  ∀ (e ps : List (List Nat)), V1.encode u = some e → ps.Perm e → V1Perm.decodeStrict ps = some u

-- F2
def modelScheduleSum_eq : Prop := V2Terms.modelScheduleSum = 26265418500000
def max_cumulative_pow_subsidy_bound : Prop := ∀ (cb fees : Nat → Nat), (∀ h, cb h ≤ V2.reward h + fees h) →
  V2.sumFrom cb 1 V2.HF_BLOCK ≤ V2Terms.modelScheduleSum + V2.sumFrom fees 1 V2.HF_BLOCK
def max_cumulative_pow_subsidy_attained : Prop := ∀ (fees : Nat → Nat),
  V2.sumFrom (fun h => V2.reward h + fees h) 1 V2.HF_BLOCK = V2Terms.modelScheduleSum + V2.sumFrom fees 1 V2.HF_BLOCK

-- F4
def safe_of_EC1 : Prop := ∀ (r : Nat) (ins : List (Nat × Nat)), r ≤ 520000 → V4Conditions.EC1 ins →
  r * V4.coinDays ins * 33 ≤ V4.INT64_MAX
def EC1_of_EC2 : Prop := ∀ (ins : List (Nat × Nat)) (S T : Nat), V4Conditions.valueSum ins ≤ S →
  (∀ x ∈ ins, x.2 ≤ T) → S * T < V4Conditions.B → V4Conditions.EC1 ins
def maxmoney_horizon : Prop :=
  V4Conditions.MAX_MONEY * 297688177 < V4Conditions.B ∧ V4Conditions.B ≤ V4Conditions.MAX_MONEY * 297688178
def consensus_bounds_insufficient_at_assessment : Prop :=
  ∃ ins : List (Nat × Nat), V4Conditions.valueSum ins ≤ V4Conditions.MAX_MONEY ∧
    (∀ x ∈ ins, x.2 ≤ V4Conditions.ASSESS - V4Conditions.GENESIS) ∧ ¬ V4Conditions.EC1 ins

-- F5
def recorded_split : Prop := ∀ (utxo : List V5Burn.Output),
  V5Burn.recorded utxo = V5Burn.adjusted utxo + V5Burn.burned utxo
def spendable_le_adjusted : Prop := ∀ (sp : V5Burn.Output → Bool) (utxo : List V5Burn.Output),
  (∀ o ∈ utxo, V5Burn.classify o = true → sp o = false) → V5Burn.spendableSum sp utxo ≤ V5Burn.adjusted utxo
def spendable_error_bound : Prop := ∀ (sp : V5Burn.Output → Bool) (utxo : List V5Burn.Output),
  V5Burn.spendableSum sp utxo ≤ V5Burn.adjusted utxo +
    10000 * (utxo.filter (fun o => sp o && V5Burn.classify o)).length
def assumption_A_needed : Prop :=
  ∃ (sp : V5Burn.Output → Bool) (utxo : List V5Burn.Output), V5Burn.adjusted utxo < V5Burn.spendableSum sp utxo
def classify_genuine : Prop := ∀ (u : List Nat), u.length ≤ 64 → (∀ b ∈ u, b ≠ 0) →
  ∀ (e : List (List Nat)), V1.encode u = some e → ∀ p ∈ e, V5Burn.classify ⟨10000, V5Burn.p2pkh p⟩ = true

end RltDscSpec.S

namespace RltDscSpec
/-- (library theorem, independent statement) pairs checked by the gate. -/
def links : List (Lean.Name × Lean.Name) :=
  [(``RltDsc.V1.decode_encode, ``S.decode_encode), (``RltDsc.V1.encode_injective, ``S.encode_injective),
   (``RltDsc.V1.encode_count, ``S.encode_count), (``RltDsc.V1.encode_payload_length, ``S.encode_payload_length),
   (``RltDsc.V1.encode_reject, ``S.encode_reject),
   (``RltDsc.V2.reachable_pow_subsidy, ``S.reachable_pow_subsidy), (``RltDsc.V2.table_floor_half, ``S.table_floor_half),
   (``RltDsc.V2.reward_tail, ``S.reward_tail), (``RltDsc.V2.issuance_bound, ``S.issuance_bound),
   (``RltDsc.V3.ratePost_range, ``S.ratePost_range), (``RltDsc.V3.ratePost_mono, ``S.ratePost_mono),
   (``RltDsc.V3.ratePost_is_loop, ``S.ratePost_is_loop), (``RltDsc.V3.bisect_bounds, ``S.bisect_bounds),
   (``RltDsc.V3.bisect_mono, ``S.bisect_mono),
   (``RltDsc.V4.threshold_post_exact, ``S.threshold_post_exact), (``RltDsc.V4.coinDays_le, ``S.coinDays_le),
   (``RltDsc.V4.no_overflow_from_inputs, ``S.no_overflow_from_inputs),
   (``RltDsc.V5.supply_telescopes, ``S.supply_telescopes), (``RltDsc.V5.pos_fees_destroyed, ``S.pos_fees_destroyed),
   (``RltDsc.V5.pow_delta_bound, ``S.pow_delta_bound),
   (``RltDsc.V1Perm.decodeP_perm, ``S.decodeP_perm), (``RltDsc.V1Perm.decodeP_sound, ``S.decodeP_sound),
   (``RltDsc.V1Perm.decodeP_complete, ``S.decodeP_complete), (``RltDsc.V1Perm.reject_duplicate, ``S.reject_duplicate),
   (``RltDsc.V1Perm.reject_missing, ``S.reject_missing), (``RltDsc.V1Perm.reject_bad_marker, ``S.reject_bad_marker),
   (``RltDsc.V1Perm.reject_bad_length, ``S.reject_bad_length), (``RltDsc.V1Perm.reject_A_in_multi, ``S.reject_A_in_multi),
   (``RltDsc.V1Perm.decodeStrict_sound, ``S.decodeStrict_sound),
   (``RltDsc.V1Perm.decodeStrict_complete, ``S.decodeStrict_complete),
   (``RltDsc.V2Terms.modelScheduleSum_eq, ``S.modelScheduleSum_eq),
   (``RltDsc.V2Terms.max_cumulative_pow_subsidy_bound, ``S.max_cumulative_pow_subsidy_bound),
   (``RltDsc.V2Terms.max_cumulative_pow_subsidy_attained, ``S.max_cumulative_pow_subsidy_attained),
   (``RltDsc.V4Conditions.safe_of_EC1, ``S.safe_of_EC1), (``RltDsc.V4Conditions.EC1_of_EC2, ``S.EC1_of_EC2),
   (``RltDsc.V4Conditions.maxmoney_horizon, ``S.maxmoney_horizon),
   (``RltDsc.V4Conditions.consensus_bounds_insufficient_at_assessment, ``S.consensus_bounds_insufficient_at_assessment),
   (``RltDsc.V5Burn.recorded_split, ``S.recorded_split), (``RltDsc.V5Burn.spendable_le_adjusted, ``S.spendable_le_adjusted),
   (``RltDsc.V5Burn.spendable_error_bound, ``S.spendable_error_bound),
   (``RltDsc.V5Burn.assumption_A_needed, ``S.assumption_A_needed), (``RltDsc.V5Burn.classify_genuine, ``S.classify_genuine)]
end RltDscSpec
