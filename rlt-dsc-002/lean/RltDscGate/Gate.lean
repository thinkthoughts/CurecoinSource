/-
RLT-DSC-002b gate (Lean side). Checks run over EVERY library constant:
  G3 headline statements Expr-equal to independent statements (61 links)
  G5 axioms ⊆ {propext, Quot.sound, Classical.choice}
  G6 every directly used constant comes from Init or a library module
  G7 no axiom / opaque / quot / @[extern] / @[implemented_by]; unsafe or partial
     constants only as compiler artefacts (no source declaration ranges)
  G10 safe constants reference only safe constants (re-checks kernel isolation)
  G9 library modules import only Init and library modules
Inventory and identity (former G1/G2/G4/G8) are compared in gate.py against the
independently committed identity registry, using `identityMain`'s output.
-/
import RltDscGate.Core
import RltDscGate.Statements
open Lean Meta Elab Command

namespace RltDscGate

def isUnsafeConst : ConstantInfo → Bool
  | .defnInfo d => d.safety != .safe
  | .axiomInfo a => a.isUnsafe
  | .opaqueInfo o => o.isUnsafe
  | .inductInfo i => i.isUnsafe
  | .ctorInfo c => c.isUnsafe
  | .recInfo r => r.isUnsafe
  | _ => false

def gateMain : CommandElabM Unit := do
  let env ← getEnv
  let mut fails : Array String := #[]
  let mut nSafe := 0
  let mut nArtefact := 0
  let consts := libConstants env
  for ci in consts do
    if isExtern env ci.name then fails := fails.push s!"FAIL G7 {ci.name}: @[extern]"
    if (Compiler.getImplementedBy? env ci.name).isSome then fails := fails.push s!"FAIL G7 {ci.name}: @[implemented_by]"
    if isUnsafeConst ci then
      -- Provenance: unsafe/partial constants are accepted only as compiler artefacts,
      -- i.e. without source declaration ranges (every elaborated declaration has them).
      if (← findDeclarationRanges? ci.name).isSome then
        fails := fails.push s!"FAIL G7 {ci.name}: authored unsafe/partial declaration"
      else nArtefact := nArtefact + 1
      continue
    nSafe := nSafe + 1
    match ci with
    | .axiomInfo _ => fails := fails.push s!"FAIL G7 {ci.name}: axiom"
    | .opaqueInfo _ => fails := fails.push s!"FAIL G7 {ci.name}: opaque"
    | .quotInfo _ => fails := fails.push s!"FAIL G7 {ci.name}: quot"
    | _ => pure ()
    for a in (← collectAxioms ci.name) do
      unless allowedAxioms.contains a do fails := fails.push s!"FAIL G5 {ci.name}: depends on axiom {a}"
    for c in ci.getUsedConstantsAsSet.toList do
      match moduleOf env c with
      | some m => unless isLibModule m || isInitModule m do
          fails := fails.push s!"FAIL G6 {ci.name} -> {c}: unexpected module {m}"
      | none => fails := fails.push s!"FAIL G6 {ci.name} -> {c}: constant outside any module"
      match env.find? c with
      | some cc => if isUnsafeConst cc then fails := fails.push s!"FAIL G10 {ci.name} -> {c}: safe constant uses unsafe constant"
      | none => pure ()
  for (i, m) in libModules env do
    for imp in env.header.moduleData[i]!.imports do
      unless isLibModule imp.module || isInitModule imp.module do
        fails := fails.push s!"FAIL G9 module {m} imports {imp.module}"
  for (thm, spec) in links do
    match env.find? thm, env.find? spec with
    | some (.thmInfo t), some (.defnInfo s) =>
      unless t.type == s.value do fails := fails.push s!"FAIL G3 {thm}: statement differs from {spec}"
      unless (moduleOf env thm).any isLibModule do fails := fails.push s!"FAIL G3 {thm}: outside library modules"
    | some _, some _ => fails := fails.push s!"FAIL G3 {thm}: not a theorem (or spec not a definition)"
    | _, _ => fails := fails.push s!"FAIL G3 {thm} or {spec} missing"
  for f in fails do IO.println f
  let mods := (libModules env).map (·.2)
  IO.println s!"MODULES {" ".intercalate (mods.toList.map toString)}"
  if fails.isEmpty then
    IO.println s!"RLT-GATE-2b: PASS constants={consts.size} safe={nSafe} compiler_artefacts={nArtefact} modules={mods.size} statements={links.length}"
  else
    throwError s!"RLT-GATE-2b: FAIL failures={fails.size}"

/-- One line per (constant, component): name TAB component TAB serialization. -/
def identityMain : CommandElabM Unit := do
  let env ← getEnv
  for ci in libConstants env do
    for (c, s) in components env ci do
      IO.println s!"{ci.name}\t{c}\t{s}"

end RltDscGate
