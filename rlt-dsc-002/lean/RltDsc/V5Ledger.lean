/-
RLT-DSC-002 · V5 — Money-supply ledger identity and fee destruction.

Model of `CBlock::ConnectBlock` bookkeeping (src/main.cpp:1676-1716):

    nValueIn  = Σ inputs of non-coinbase txs,  nValueOut = Σ outputs of all txs
    nFees     = Σ (in − out) over txs that are neither coinbase nor coinstake
    nMint     = nValueOut − nValueIn + nFees                     (line 1713)
    supplyₙ   = supplyₙ₋₁ + nValueOut − nValueIn                 (line 1714)

Values are `Int` because the C++ uses signed `int64`; MoneyRange checks
(lines 1456, 1527) bound them, and C++ overflow is excluded by those checks
(implementation correspondence, outside these theorems).
-/
namespace RltDsc.V5

structure Tx where
  valueIn  : Int
  valueOut : Int

structure Block where
  coinbaseOut : Int
  coinstake   : Option Tx
  txs         : List Tx

def Block.valueIn (b : Block) : Int :=
  (b.coinstake.map Tx.valueIn).getD 0 + (b.txs.map Tx.valueIn).sum

def Block.valueOut (b : Block) : Int :=
  b.coinbaseOut + (b.coinstake.map Tx.valueOut).getD 0 + (b.txs.map Tx.valueOut).sum

def Block.fees (b : Block) : Int := (b.txs.map fun t => t.valueIn - t.valueOut).sum

def Block.stakeReward (b : Block) : Int :=
  (b.coinstake.map fun t => t.valueOut - t.valueIn).getD 0

def Block.mint (b : Block) : Int := b.valueOut - b.valueIn + b.fees

def supply (s0 : Int) : List Block → Int
  | [] => s0
  | b :: bs => supply (s0 + b.valueOut - b.valueIn) bs

theorem sum_sub (l : List Tx) :
    (l.map fun t => t.valueIn - t.valueOut).sum = (l.map Tx.valueIn).sum - (l.map Tx.valueOut).sum := by
  induction l with
  | nil => simp
  | cons t ts ih => simp [ih]; omega

/-- (a) per block: ΔSupply = nMint − nFees. -/
theorem delta_eq_mint_sub_fees (b : Block) : b.valueOut - b.valueIn = b.mint - b.fees := by
  simp [Block.mint]

/-- (b) telescoping over a chain of blocks. -/
theorem supply_telescopes (s0 : Int) (bs : List Block) :
    supply s0 bs = s0 + (bs.map fun b => b.mint - b.fees).sum := by
  induction bs generalizing s0 with
  | nil => simp [supply]
  | cons b bs ih =>
    simp only [supply, ih, List.map_cons, List.sum_cons]
    rw [← delta_eq_mint_sub_fees]; omega

/-- (c) decomposition: ΔSupply = coinbase + stake reward − fees. -/
theorem delta_decomposition (b : Block) :
    b.valueOut - b.valueIn = b.coinbaseOut + b.stakeReward - b.fees := by
  unfold Block.valueOut Block.valueIn Block.stakeReward Block.fees
  rw [sum_sub]
  cases b.coinstake <;> simp <;> omega

/-- (c') PoS block: CheckBlock forces an empty coinbase (main.cpp:2185), so
fees are destroyed: ΔSupply = stakeReward − fees. -/
theorem pos_fees_destroyed (b : Block) (hcb : b.coinbaseOut = 0) :
    b.valueOut - b.valueIn = b.stakeReward - b.fees := by
  rw [delta_decomposition, hcb]; omega

/-- (c'') with the coinstake bound (main.cpp:1510):
stakeReward ≤ R − minFee + MIN_TX_FEE. -/
theorem pos_delta_bound (b : Block) (R minFee : Int) (hcb : b.coinbaseOut = 0)
    (hs : b.stakeReward ≤ R - minFee + 100) :
    b.valueOut - b.valueIn ≤ R - minFee + 100 - b.fees := by
  rw [pos_fees_destroyed b hcb]; omega

/-- (c''') PoW block: the coinbase bound (main.cpp:1738) coinbase ≤ subsidy + fees
gives ΔSupply ≤ subsidy (fees are reclaimed, never created). -/
theorem pow_delta_bound (b : Block) (subsidy : Int) (hnost : b.coinstake = none)
    (hcb : b.coinbaseOut ≤ subsidy + b.fees) :
    b.valueOut - b.valueIn ≤ subsidy := by
  rw [delta_decomposition]
  simp [Block.stakeReward, hnost]; omega

/-- (d) burned registration outputs (10,000 units each) remain inside the
recorded supply; spendable supply is the recorded supply minus them. -/
theorem spendable_le (recorded burnedOutputs : Int) (h : 0 ≤ burnedOutputs) :
    recorded - 10000 * burnedOutputs ≤ recorded := by omega

end RltDsc.V5
