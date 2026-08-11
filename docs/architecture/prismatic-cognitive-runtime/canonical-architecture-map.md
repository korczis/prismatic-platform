# Canonical Architecture Map — Prismatic Cognitive Runtime

> 🇨🇿 Jedna kanonická architektura. Vrstvy, lifecycle, compile/execute pipeline, role komponent.
> Vše ověřeno proti kódu; `path:line` v [evidence-index.md](evidence-index.md).

## 1. Layer diagram

```
┌──────────────────────────────────────────────────────────────────────┐
│ INTENT LAYER                                                           │
│   Mission / NL  ──► LLM.IRGenerator (LLM)  │  programmatic builders    │
└──────────────────────────────────────────────────────────────────────┘
                              │
┌──────────────────────────────────────────────────────────────────────┐
│ COMPILE LAYER (apps/prismatic_ir_pvm)                                  │
│   HIR.Workflow ─► MIR.Plan ─► LIR.Case ─► IR.Case ─► PVM.Program       │
│      (intent)     (phases)    (DAG)       (CANON)    (bytecode)        │
│   compile_to_mir  compile_to_lir  to_ir_case   PVM.Compiler.compile    │
└──────────────────────────────────────────────────────────────────────┘
                              │
┌──────────────────────────────────────────────────────────────────────┐
│ RUNTIME LAYER                                                          │
│   PVM.Executor (fetch-decode-execute) ─ PVM.Runtime (registers/IP)     │
│   PVM.Scheduler · StateManager · Tracer · Checkpoint · CircuitBreaker  │
│   CostModel · TypeSystem · GraphMemory (belief cache)                  │
└──────────────────────────────────────────────────────────────────────┘
                              │
┌──────────────────────────────────────────────────────────────────────┐
│ EFFECT / PERSISTENCE LAYER                                             │
│   MCP tools (LLM.MCPIntegration JSON-RPC) · PostgreSQL (ir_cases,      │
│   pvm_programs, executions) · ETS Blackboard · Mycelium PubSub         │
└──────────────────────────────────────────────────────────────────────┘
                              │
┌──────────────────────────────────────────────────────────────────────┐
│ SURFACE LAYER (apps/prismatic_web)                                     │
│   /admin/llm-pvm-repl (REPL) · /hub/dd/decisions/runtime (trace) ·     │
│   MCP tools (pvm.*, ir.*)                                              │
└──────────────────────────────────────────────────────────────────────┘
                              │
                  feedback ──► LLM.IRGenerator refinement loop
```

## 2. Runtime lifecycle

1. **Intent** → `IRPipeline.execute_from_intent/2` ([ir_pipeline.ex](../../../apps/prismatic_ir_pvm/lib/ir_pipeline.ex)) nebo přímý `IR.Case`.
2. **Compile** → `PVM.Compiler.compile/1` ([compiler.ex:46](../../../apps/prismatic_ir_pvm/lib/pvm/compiler.ex)):
   `Validator.validate_comprehensive` → Kahn topological sort (:71-122) → `detect_parallel_groups` → `allocate_registers` (:175) → `compile_instructions` → `attach_cost_estimate` (:280).
3. **Execute** → `PVM.Executor.execute/1` ([executor.ex:67](../../../apps/prismatic_ir_pvm/lib/pvm/executor.ex)) → `execute_loop/2` (:118):
   `Runtime.current_instruction` → `dispatch_instruction_impl` (:171) → `Runtime.advance_pointer` → repeat → `:end_of_program`.
4. **Persist** → stores (CaseStore/ProgramStore/ExecutionStore) → PostgreSQL; blackboard adapter → ETS.
5. **Feedback** → `LLM.IRGenerator` refinement loop feeds validation errors back to LLM.

## 3. Compile pipeline (stage reality)

| Stage | Function (path:line) | Reality |
|---|---|---|
| HIR→MIR | `HIR.Compiler.compile_to_mir/1` (hir/compiler.ex:73) | implemented — strategy dispatch (:comprehensive/:quick/:cost_optimized/:stealth) |
| MIR→LIR | `MIR.Compiler.compile_to_lir/1` (mir/compiler.ex:47) | implemented — ops→nodes, deps→edges |
| LIR→IR | `LIR.Case.to_ir_case/1` (lir/case.ex:136) | implemented — structural shim |
| IR→Bytecode | `PVM.Compiler.compile/1` (pvm/compiler.ex:46) | implemented — topo-sort + register alloc + emit |
| Node→Opcode | `map_node_kind_to_op/1` (pvm/compiler.ex:238-243) | implemented but maps only 6 IR kinds → 6 core opcodes |
| Execute | `PVM.Executor` handlers | **partial** — 6 core handlers simulate; 38 opcodes unimplemented |

## 4. Component roles

- **Context compression**: NENÍ ve live pipeline. Samostatný archival concern (session-context aging markdown→summary→IR→PVM-bin). Detail → [context-compression.md](context-compression.md).
- **LLM provider**: backend target, ne architektura. Volán jen instrukcí `:mcp_call` přes `LLM.MCPIntegration` (JSON-RPC). Generace IR přes `LLM.IRGenerator`.
- **MCP exposure**: 19 IR/PVM nástrojů (`pvm.*` 9, `ir.*` 10) v `apps/prismatic_mcp`, guarded `Code.ensure_loaded?`.
- **Graph memory**: `PVM.GraphMemory` 3-tier belief cache (in-memory; persistence neúplná) + ETS blackboard pro IR grafy + PostgreSQL pro IR.Case/PVM.Program.
- **Tracing/observability**: `PVM.Tracer` (step_trace, fault, replay) + telemetry events `[:prismatic_ir_pvm, …]`.
- **Scheduler**: `PVM.Scheduler` GenServer, 5 strategií, work-stealing, starvation prevention.
- **Storage**: PostgreSQL primární (JSONB), ETS blackboard, KuzuDB DISABLED (GLIBC).
- **LiveView/REPL**: `/admin/llm-pvm-repl` (compile + token savings), `/hub/dd/decisions/runtime` (10-stage trace).

## 5. Required architecture model (prompt) vs reality

Požadovaný model `NL → parser → HIR → MIR → LIR → bytecode → runtime → artifacts → feedback`
**existuje a je implementovaný na úrovni struktury a kompilace**. Odchylky od ideálu:

- Mezi LIR a bytecode je shim přes `IR.Case` (LIR není kompilován nativně do PVM) — `lib/lir/case.ex:136`.
- „Runtime → artifacts" je z větší části simulace (stub handlery), s výjimkou `:mcp_call`.
- „Feedback into IR" existuje jen jako LLM refinement loop při generaci, ne jako runtime-driven re-compilation.
