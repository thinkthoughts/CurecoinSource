/-
RLT-DSC-002b · H2 — Gate core without name-based exclusions.

Inventory = EVERY constant whose defining module (Environment module index,
set by Lean from the .olean that declared it) is a library module. No
declaration is excluded by name or by environment-extension flags; compiler-
generated constants (recursors, casesOn, equation lemmas, matchers, …) are
inventoried, checked and pinned like hand-written ones.

Identity components (serialized canonically; SHA-256 computed outside Lean):
  meta   kind, module, universe parameters, safety, reducibility status and the
         kind-specific header (inductive/ctor/recursor fields, definition hints)
  stmt   the type (for theorems: the statement)
  proof  the proof term (theorems only)
  defn   the definition body (definitions), opaque value, recursor rule RHSs
Serialization is a hash-consed node table of the `Expr` DAG: structurally equal
subterms share one node. Binder names are omitted (bound variables are de Bruijn
indices): they carry no logical content, and their hygiene scopes
(`x._@.<module>._hyg.N`) change when unrelated text earlier in a file changes.
The identity is therefore exact up to alpha-equivalence. `mdata` contents are
omitted (the kernel ignores them); binder info (explicit/implicit/…) is kept.
-/
import Lean
import Std.Data.HashMap
open Lean

namespace RltDscGate

def libRoots : List Name := [`RltDsc, `RltDsc002a, `RltDsc002b]
def isLibModule (m : Name) : Bool := libRoots.any fun r => r == m || r.isPrefixOf m
def isInitModule (m : Name) : Bool := m == `Init || (`Init).isPrefixOf m
def allowedAxioms : List Name := [``propext, ``Quot.sound, ``Classical.choice]

def moduleOf (env : Environment) (n : Name) : Option Name :=
  (env.getModuleIdxFor? n).map fun idx => env.header.moduleNames[idx.toNat]!

def libModules (env : Environment) : Array (Nat × Name) := Id.run do
  let mut out := #[]
  for i in [0:env.header.moduleNames.size] do
    let m := env.header.moduleNames[i]!
    if isLibModule m then out := out.push (i, m)
  return out

/-- Every constant declared in a library module (no exclusions), sorted by name. -/
def libConstants (env : Environment) : Array ConstantInfo := Id.run do
  let mut out := #[]
  for (i, _) in libModules env do
    for n in env.header.moduleData[i]!.constNames do
      if let some ci := env.find? n then out := out.push ci
  return out.qsort (fun a b => a.name.toString < b.name.toString)

def serLevel : Level → String
  | .zero => "0"
  | .succ l => "(s " ++ serLevel l ++ ")"
  | .max a b => "(max " ++ serLevel a ++ " " ++ serLevel b ++ ")"
  | .imax a b => "(imax " ++ serLevel a ++ " " ++ serLevel b ++ ")"
  | .param n => "(p " ++ n.toString ++ ")"
  | .mvar m => "(lmvar " ++ m.name.toString ++ ")"

def serBI : BinderInfo → String
  | .default => "d" | .implicit => "i" | .strictImplicit => "s" | .instImplicit => "c"

structure SerState where
  ids : Std.HashMap Expr Nat := {}
  out : Array String := #[]

partial def serE (e : Expr) : StateM SerState Nat := do
  if let some i := (← get).ids[e]? then return i
  let node ← match e with
    | .bvar i => pure s!"bvar {i}"
    | .fvar id => pure s!"fvar {id.name}"
    | .mvar id => pure s!"mvar {id.name}"
    | .sort l => pure s!"sort {serLevel l}"
    | .const n ls => pure s!"const {n} [{",".intercalate (ls.map serLevel)}]"
    | .app f a => do let x ← serE f; let y ← serE a; pure s!"app {x} {y}"
    | .lam _ t b bi => do let x ← serE t; let y ← serE b; pure s!"lam {serBI bi} {x} {y}"
    | .forallE _ t b bi => do let x ← serE t; let y ← serE b; pure s!"pi {serBI bi} {x} {y}"
    | .letE _ t v b nd => do
        let x ← serE t; let y ← serE v; let z ← serE b; pure s!"let {nd} {x} {y} {z}"
    | .lit (.natVal v) => pure s!"nat {v}"
    | .lit (.strVal s) => pure s!"str {s.quote}"
    | .mdata _ b => do let x ← serE b; pure s!"mdata {x}"
    | .proj s i b => do let x ← serE b; pure s!"proj {s} {i} {x}"
  let st ← get
  let i := st.out.size
  set { st with ids := st.ids.insert e i, out := st.out.push node }
  return i

/-- Canonical one-line serialization (nodes separated by U+0001). -/
def serExpr (e : Expr) : String :=
  let (root, st) := (serE e).run {}
  "\x01".intercalate (st.out.toList ++ [s!"root {root}"])

def serHints : ReducibilityHints → String
  | .opaque => "opaque" | .abbrev => "abbrev" | .regular h => s!"regular {h}"

def serSafety : DefinitionSafety → String
  | .safe => "safe" | .unsafe => "unsafe" | .partial => "partial"

def kindOf : ConstantInfo → String
  | .thmInfo _ => "thm" | .defnInfo _ => "def" | .axiomInfo _ => "axiom" | .opaqueInfo _ => "opaque"
  | .inductInfo _ => "induct" | .ctorInfo _ => "ctor" | .recInfo _ => "rec" | .quotInfo _ => "quot"

def serReducibility : ReducibilityStatus → String
  | .reducible => "reducible" | .semireducible => "semireducible" | .irreducible => "irreducible"

def metaOf (env : Environment) (ci : ConstantInfo) : String :=
  let base := s!"kind={kindOf ci} module={(moduleOf env ci.name).getD `none} levels={ci.levelParams} reducibility={serReducibility (getReducibilityStatusCore env ci.name)}"
  let extra := match ci with
    | .defnInfo d => s!" safety={serSafety d.safety} hints={serHints d.hints} all={d.all}"
    | .thmInfo t => s!" all={t.all}"
    | .opaqueInfo o => s!" unsafe={o.isUnsafe} all={o.all}"
    | .axiomInfo a => s!" unsafe={a.isUnsafe}"
    | .inductInfo i => s!" params={i.numParams} indices={i.numIndices} all={i.all} ctors={i.ctors} nested={i.numNested} rec={i.isRec} unsafe={i.isUnsafe} reflexive={i.isReflexive}"
    | .ctorInfo c => s!" induct={c.induct} cidx={c.cidx} params={c.numParams} fields={c.numFields} unsafe={c.isUnsafe}"
    | .recInfo r => s!" all={r.all} params={r.numParams} indices={r.numIndices} motives={r.numMotives} minors={r.numMinors} k={r.k} unsafe={r.isUnsafe} rules={r.rules.map fun x => (x.ctor, x.nfields)}"
    | .quotInfo q => s!" quotkind={match q.kind with | .type => "type" | .ctor => "ctor" | .lift => "lift" | .ind => "ind"}"
  base ++ extra

/-- Identity components of one constant: (component, serialization). -/
def components (env : Environment) (ci : ConstantInfo) : List (String × String) :=
  let common := [("meta", metaOf env ci), ("stmt", serExpr ci.type)]
  match ci with
  | .thmInfo t => common ++ [("proof", serExpr t.value)]
  | .defnInfo d => common ++ [("defn", serExpr d.value)]
  | .opaqueInfo o => common ++ [("defn", serExpr o.value)]
  | .recInfo r => common ++ [("defn", "\x02".intercalate (r.rules.map fun x => serExpr x.rhs))]
  | _ => common

end RltDscGate
