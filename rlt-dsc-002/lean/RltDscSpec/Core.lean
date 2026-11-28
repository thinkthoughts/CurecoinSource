/-
RLT-DSC-002a · F3 — Gate core: declaration enumeration, fingerprints, checks.
Policy (fail closed):
  G1 every registered declaration exists          G2 kind matches the registry
  G3 headline theorem types equal independent statements (RltDscSpec.Statements)
  G4 type/value fingerprints equal the registry   G5 axioms ⊆ {propext, Quot.sound, Classical.choice}
  G6 dependencies only from Init or library modules
  G7 forbidden constructs: axiom, opaque, unsafe/partial, extern, implemented_by
  G8 no unregistered declaration in library modules
-/
import Lean
open Lean Meta Elab Command

namespace RltDscSpec

structure Entry where
  name : Name
  kind : String
  tyHash : UInt64
  valHash : UInt64
  deriving Repr, BEq

def allowedAxioms : List Name := [``propext, ``Quot.sound, ``Classical.choice]
def libRoots : List Name := [`RltDsc, `RltDsc002a]

def isLibModule (m : Name) : Bool := libRoots.any (fun r => r == m || r.isPrefixOf m)
def isInitModule (m : Name) : Bool := m == `Init || (`Init).isPrefixOf m

def moduleOf (env : Environment) (n : Name) : Option Name :=
  (env.getModuleIdxFor? n).map fun idx => env.header.moduleNames[idx.toNat]!

def kindOf : ConstantInfo → String
  | .thmInfo _ => "thm" | .defnInfo _ => "def" | .axiomInfo _ => "axiom" | .opaqueInfo _ => "opaque"
  | .inductInfo _ => "induct" | .ctorInfo _ => "ctor" | .recInfo _ => "rec" | .quotInfo _ => "quot"

def autoSuffixes : List String :=
  ["inj", "injEq", "sizeOf_spec", "noConfusionType", "below", "brecOn", "binductionOn", "ibelow",
   "induct", "mutual_induct", "eq_def", "casesOn", "recOn", "rec", "noConfusion", "ctorIdx"]

def isAuto (env : Environment) (n : Name) : Bool :=
  n.isInternal || isAuxRecursor env n || isNoConfusion env n || env.isProjectionFn n ||
  Meta.isMatcherCore env n ||
  match n with
  | .str _ s => autoSuffixes.contains s || s.startsWith "eq_" || s.startsWith "match_" || s.startsWith "proof_"
  | _ => false

def fingerprint (ci : ConstantInfo) : Entry :=
  let v : UInt64 := match ci with
    | .defnInfo d => d.value.hash
    | _ => 0
  { name := ci.name, kind := kindOf ci, tyHash := ci.type.hash, valHash := v }

/-- All non-automatic declarations stored in library modules, sorted by name. -/
def libDecls (env : Environment) : Array ConstantInfo := Id.run do
  let mut out := #[]
  for i in [0:env.header.moduleNames.size] do
    let m := env.header.moduleNames[i]!
    if isLibModule m then
      for n in env.header.moduleData[i]!.constNames do
        if !isAuto env n then
          if let some ci := env.find? n then out := out.push ci
  return out.qsort (fun a b => a.name.toString < b.name.toString)

end RltDscSpec
