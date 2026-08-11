# IR Dialect Inventory — Prismatic Cognitive Runtime

> 🇨🇿 Každá IR-like reprezentace v repu. „IR" je v Prismatic **přetížený pojem** — některé
> jsou skutečné dialekty kompilační pipeline, jiné epistemic grafy, decision contracts, nebo
> dokonce jen routing envelope. Klasifikace: `canonical` / `pipeline` / `epistemic` /
> `orchestration` / `domain` / `not-an-IR`.

## Pipeline dialects (the real compiler chain)

### HIR.Workflow — `lib/hir/workflow.ex:80` — canonical (pipeline)
- defstruct: `[:id, :version, :goal, :description, :strategy, :constraints, :inputs, :outputs, :metadata, :created_at]`
- Input: NL intent (via LLM). Output: `MIR.Plan`. Transform: `HIR.Compiler.compile_to_mir/1`.
- Strategy enum: `:quick | :comprehensive | :targeted | :stealth | :cost_optimized | :time_optimized | :quality_optimized | :custom`.

### MIR.Plan — `lib/mir/plan.ex:91` — canonical (pipeline)
- defstruct: `[:id, :version, :hir_id, :strategy, :phases, :operations, :type_constraints, :cost_estimate, :metadata]`
- Input: `HIR.Workflow`. Output: `LIR.Case`. Transform: `MIR.Compiler.compile_to_lir/1`.

### LIR.Case — `lib/lir/case.ex:73` — pipeline (wrapper, migration-in-progress)
- defstruct: `[:id, :version, :created_at, :mir_id, :pilot_scenario, :metadata, :nodes, :edges, :outputs]`
- Doc (lir/case.ex:30) declares intent to **eventually replace IR.Case**. Today a structural wrapper via `to_ir_case/1`/`from_ir_case/1`.

### IR.Case — `lib/ir/case.ex:31` — **CANONICAL execution form**
- defstruct: `[:case_id, :version, :created_at, :pilot_scenario, :metadata, :nodes, :edges, :outputs]`
- Richest tooling: Validator, Linter, Serializer, FlowAnalysis, BeliefNetwork, Evidence, Hypothesis.
- The unit consumed by `PVM.Compiler.compile/1`. Produced by 4 generators (LLM, OSINT, session-context, LIR shim).

### PVM.Program / PVM.Instruction — `lib/pvm/program.ex:41`, `lib/pvm/instruction.ex:85` — bytecode
- Program: `[:id, :version, :source_ir_id, :compiled_at, :instructions, :registers, :parallel_groups, :resource_limits, :metadata]`
- Instruction: `[:op, :id, :node_id, :args, :inputs, :outputs, :metadata]` — 50 opcodes (see [pvm-isa-draft.md](pvm-isa-draft.md)).

## Epistemic / reasoning dialects (NOT the compiler pipeline)

### EpRun IR.V1 — `apps/prismatic_core/lib/ep_run/ir.ex:288` — epistemic
- `IRNode.V1` (:14): `[:id, :kind, :text, meta]` kinds `:query|:evidence|:synthesis`
- `IREdge.V1` (:155): `[:from, :to, :kind]` kinds `:supports|:contradicts|:derives`
- `IR.V1` (:288): `[:nodes, :edges]`. Container `EpRun.V1` (ep_run.ex:22).
- Purpose: graf logické struktury argumentu/inference. **Není workflow execution** — modeluje reasoning, ne provádění.

### Prismatic.Formal.EpistemicIR — `apps/prismatic/lib/prismatic/formal/epistemic_ir.ex:38` — epistemic (formal verification)
- defstruct: `[:id, :type, :status, :confidence, :content, :provenance, :context, :dependencies, :metadata, :timestamp, :version]`
- type `:claim|:evidence|:proof|:verdict`; provenance `:kuzu|:prolog|:lean4|:trinity_bridge|:epistemic_engine`.
- Wraps formal-system výsledky (Trinity Bridge). Aktivně volán z `VerdictSchema` (verdict_schema.ex:49…).

## Decision / orchestration dialects

### Prismatic.Decision — `apps/prismatic_core/lib/prismatic/decision.ex:41` — decision contract
- defstruct: `[:id, :input, :normalized, :features, :reasoning, :uncertainty, :decision, :confidence, :explanation, :metadata, :errors, :stage]`
- Flows through 6-stage `DecisionPipeline`. Audit task hlásí ~4,578 decision-logic violations mimo kanonickou pipeline.

### Orchestration.Canonical.IRCase — `apps/prismatic/lib/prismatic/orchestration/canonical/ir_case.ex:43` — orchestration bridge
- defstruct: `[:case_id, :session_id, :entities, :hypotheses, :tasks, :invariants, :created_at]`
- Vstupní bod z business logiky (entities+tasks) DO kompilační pipeline (`compile_to_lir/1`:157, `to_hir/1`:142).

### Orchestration.Canonical.PVMPlan — `apps/prismatic/lib/prismatic/orchestration/canonical/pvm_plan.ex:40` — orchestration
- defstruct: `[:plan_id, :case_id, :jobs, :dependencies, :constraints, :execution_strategy, :compiled_at]`
- Job-level plán (coarser než bytecode); kompiluje do `PVM.Program`.

### Prismatic.LLM.IR.V2 — `apps/prismatic/lib/prismatic/llm/ir/v2.ex:131` — society/agent coordination
- defstruct: `[:version, :society_id, :case_id, :title, :description, :steps, :connections, :roles, :progress, :policy, :metadata, …]`
- Multi-agent koordinace pro `Society.Instance`. Uloženo jako JSONB (`ir_json`) v `society.ex:21`.

## Domain / utility

### Investigations.IR.CaseIR — `apps/prismatic/lib/prismatic/investigations/ir/case_ir.ex:37` — domain (entity extraction)
- defstruct: `[:title, :entities, :relations, :notes]`. `from_free_text/1` (LLM) / `from_hard_data/1`. Izolované, bez externích callerů.

### Prismatic.Orchestrator.Workflow — `apps/prismatic/lib/prismatic/orchestrator/workflow.ex:55` — runtime workflow (NOT compiler IR)
- Runtime scheduling struct z YAML (`.aiad/workflows/*.workflow.md`). Distinct od `HIR.Workflow`.

### Prismatic.IR.Packet — `apps/prismatic/lib/prismatic/ir/packet.ex:85` — **NOT-AN-IR**
- „IR" = **Internal Routing**. Module-to-module message envelope. Jmenná kolize, žádný vztah ke kompilační pipeline.

## Generators (produce IR.Case, no own dialect)

- `LLM.IRGenerator` — `lib/llm/ir_generator.ex:213` — NL → IR.Case (LLM + refinement)
- `LLM.OsintIRGenerator` — `lib/llm/osint_ir_generator.ex` — OSINT params → IR.Case (kinds: `:osint_fetch|:osint_analyze|:osint_correlate|:osint_risk|:osint_report`)
- `PrismaticClaude.SessionContext.IRGenerator` — session markdown → IR.Case

## Summary

| Dialect | Classification | Canonical? |
|---|---|---|
| IR.Case | pipeline | **YES — canonical execution form** |
| HIR.Workflow / MIR.Plan / LIR.Case | pipeline | YES (stages) |
| PVM.Program / PVM.Instruction | bytecode | YES |
| EpRun IR.V1 | epistemic | separate domain (keep) |
| Formal.EpistemicIR | epistemic | separate domain (keep) |
| Prismatic.Decision | decision | separate domain (keep) |
| Canonical.IRCase / PVMPlan | orchestration | bridge (keep) |
| LLM.IR.V2 | society | adapter (keep) |
| Investigations.IR.CaseIR | domain | isolated (document) |
| Orchestrator.Workflow | runtime | not compiler IR (rename candidate) |
| IR.Packet | not-an-IR | misleading name (rename candidate) |
