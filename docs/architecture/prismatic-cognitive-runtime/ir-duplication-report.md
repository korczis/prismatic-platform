# IR Duplication Report — Prismatic Cognitive Runtime

> 🇨🇿 Překryvy a kolize pojmů „IR"/„PVM"/„Workflow". **Žádná riziková konsolidace se zde
> neprovádí** — jen identifikace, klasifikace a doporučená bezpečná akce. Migrace patří do
> samostatné, testy-krytné mise.

## Duplication matrix

### D1: `IR.Case` ⟷ `LIR.Case` — REAL duplication, in-progress migration
- A: `apps/prismatic_ir_pvm/lib/ir/case.ex:31` · B: `apps/prismatic_ir_pvm/lib/lir/case.ex:73`
- Overlap: identická DAG struktura (nodes/edges/outputs/pilot_scenario). LIR.Case je dnes wrapper s `mir_id` + `to_ir_case/1`.
- Difference: LIR.Case má `mir_id` (traceability), jinak shodné.
- Risk: **medium** — dvojí typ pro stejný koncept, shim přes `to_ir_case` při každé kompilaci.
- Canonical owner: **`IR.Case`** (richer tooling, consumed by PVM.Compiler).
- Action: **document + keep**. Migrace LIR→PVM nativně (bez IR.Case shim) je samostatná mise. Dokud neproběhne, IR.Case zůstává kanonický.

### D2: `Orchestration.Canonical.IRCase` ⟷ `IR.Case` — naming collision, different layers
- A: `apps/prismatic/lib/prismatic/orchestration/canonical/ir_case.ex:43` · B: `apps/prismatic_ir_pvm/lib/ir/case.ex:31`
- Overlap: oba „IR Case", oba popisují investigation workflow.
- Difference: Canonical.IRCase má entities/hypotheses/tasks (business); IR.Case má nodes/edges (compiler). Canonical.IRCase **kompiluje DO** IR.Case (`compile_to_lir/1`:157).
- Risk: **low (conceptual confusion only)** — funkčně je to entry-point vs execution-form.
- Action: **document**. Zvážit přejmenování `Canonical.IRCase` → `Canonical.MissionSpec` v budoucnu (rename = breaking, mimo scope).

### D3: `Orchestration.Canonical.PVMPlan` ⟷ `PVM.Program` — naming collision, different granularity
- A: `apps/prismatic/lib/prismatic/orchestration/canonical/pvm_plan.ex:40` · B: `apps/prismatic_ir_pvm/lib/pvm/program.ex:41`
- Overlap: oba „PVM" plán k provedení.
- Difference: PVMPlan = job-level (sequential/parallel/mixed jobs); PVM.Program = instruction-level bytecode. PVMPlan kompiluje do PVM.Program.
- Risk: **low** — coarse vs fine. Action: **document**.

### D4: `HIR.Workflow` ⟷ `Prismatic.Orchestrator.Workflow` — naming collision, unrelated
- A: `apps/prismatic_ir_pvm/lib/hir/workflow.ex:80` · B: `apps/prismatic/lib/prismatic/orchestrator/workflow.ex:55`
- Overlap: jen jméno „Workflow" + pole steps/dependencies.
- Difference: HIR.Workflow = compiler IR dialekt; Orchestrator.Workflow = runtime YAML scheduling struct. Nepropojené.
- Risk: **low**. Action: **document**. Orchestrator.Workflow je rename kandidát (`AgentRunbook`?) — mimo scope.

### D5: `EpRun IR.V1` ⟷ `Formal.EpistemicIR` — overlapping epistemic concepts, different roles
- A: `apps/prismatic_core/lib/ep_run/ir.ex:288` · B: `apps/prismatic/lib/prismatic/formal/epistemic_ir.ex:38`
- Overlap: oba modelují epistemic content (id, kind/type, content, confidence, status).
- Difference: IR.V1 = reasoning-session **graf** (proces); EpistemicIR = single verification **node** (výsledek). Různé domény.
- Risk: **none (no dedup needed)**. Action: **keep both**, document the distinction.

### D6: `Investigations.IR.CaseIR` ⟷ `Canonical.IRCase` — precursor vs bridge
- A: `apps/prismatic/lib/prismatic/investigations/ir/case_ir.ex:37` · B: `…/canonical/ir_case.ex:43`
- Overlap: oba „IR Case" v app `prismatic`, oba mají entities.
- Difference: CaseIR = entity-extraction z NLP (title/entities/relations/notes); Canonical.IRCase = orchestration bridge. CaseIR je feeder, ne duplikát.
- Risk: **low**. Action: **document**. CaseIR nemá externí callery → kandidát na konsolidaci do Canonical.IRCase později (ověřit dead-code statust).

### D7: `Prismatic.IR.Packet` — false-positive "IR"
- `apps/prismatic/lib/prismatic/ir/packet.ex:85` — „IR" = Internal Routing.
- Risk: **none functionally; high confusion**. Action: **rename kandidát** (`Routing.Packet`) — mimo scope, vyžaduje grep callerů + test.

## Consolidation guidance (NOT executed)

| Pair | Immediate action | Future (separate mission) |
|---|---|---|
| D1 IR.Case/LIR.Case | document, keep IR.Case canonical | native LIR→PVM compile, retire shim |
| D2 Canonical.IRCase | document | rename → MissionSpec |
| D3 PVMPlan/Program | document | — (granularity is legitimate) |
| D4 HIR.Workflow/Orchestrator.Workflow | document | rename Orchestrator.Workflow |
| D5 EpRun/EpistemicIR | keep both | — |
| D6 CaseIR | document; verify callers | maybe fold into Canonical.IRCase |
| D7 IR.Packet | document misnomer | rename → Routing.Packet |

**Princip**: žádné přejmenování ani slučování bez (a) grepu reálných call-sites a (b) regresních testů.
Tento report je mapa, ne patch.
