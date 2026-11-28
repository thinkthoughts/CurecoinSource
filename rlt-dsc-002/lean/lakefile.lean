import Lake
open Lake DSL

package rltDsc

@[default_target]
lean_lib RltDsc

-- RLT-DSC-002a additions (kept separate so RLT-DSC-002 evidence stays byte-identical)
@[default_target]
lean_lib RltDsc002a

-- RLT-DSC-002a verification gate: independent specification registry + checker
lean_lib RltDscSpec

-- RLT-DSC-002b additions
@[default_target]
lean_lib RltDsc002b

-- RLT-DSC-002b verification gate (supersedes RltDscSpec; RltDscSpec kept for evidence)
lean_lib RltDscGate
