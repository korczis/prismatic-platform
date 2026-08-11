# Evidence Index — Prismatic Cognitive Runtime

> 🇨🇿 Soubor-po-souboru evidence pro IR/PVM. Maturita: `implemented` / `partial` / `inferred` / `missing`.
> Cesty jsou relativní k repo rootu. Sebráno 2026-06-28 přes read-only Explore agenty.

## Layer legend

`HIR` high-level IR · `MIR` mid IR · `LIR` low IR · `IR` canonical DAG · `BC` bytecode ·
`RT` runtime · `CC` compiler · `LLM` LLM/MCP · `MCP` MCP exposure · `UI` web/REPL ·
`ST` storage · `DOC` docs · `TST` tests

## Core app: `apps/prismatic_ir_pvm/`

| Path | Module | Layer | Responsibility | Maturity |
|---|---|---|---|---|
| `lib/prismatic_ir_pvm/application.ex:43` | `PrismaticIrPvm.Application` | RT | Supervision: Repo, ETS Cache, MyceliumIntegration, PVM.ExecutionSupervisor, RuntimeRegistry | implemented |
| `lib/hir/workflow.ex:80` | `HIR.Workflow` | HIR | Intent + strategy + I/O artifacts | implemented |
| `lib/hir/compiler.ex:73` | `HIR.Compiler` | CC | `compile_to_mir/1` (strategy dispatch, phase/op gen) | implemented |
| `lib/mir/plan.ex:91` | `MIR.Plan` | MIR | Phases + operations + cost estimate | implemented |
| `lib/mir/compiler.ex:47` | `MIR.Compiler` | CC | `compile_to_lir/1` (ops→nodes, deps→edges) | implemented |
| `lib/lir/case.ex:73` | `LIR.Case` | LIR | DAG wrapper of IR.Case + mir_id; `to_ir_case/1` (:136) | implemented |
| `lib/lir/validator.ex:18` | `LIR.Validator` | LIR | LIR structural validation | implemented |
| `lib/ir/case.ex:31` | `IR.Case` | IR | **Canonical** declarative execution DAG | implemented |
| `lib/ir/node.ex:42` | `IR.Node` | IR | DAG node (kinds: input/transform/side_effect/decision/aggregate/mcp_call) | implemented |
| `lib/ir/edge.ex:36` | `IR.Edge` | IR | DAG edge (data/control) | implemented |
| `lib/ir/validator.ex` | `IR.Validator` | IR | `validate_comprehensive/1` (511-line test) | implemented |
| `lib/ir/linter.ex` | `IR.Linter` | IR | Style/correctness lint | implemented |
| `lib/ir/serializer.ex` | `IR.Serializer` | IR | JSON (de)serialization | implemented |
| `lib/ir/flow_analysis.ex` | `IR.FlowAnalysis` | IR | Data-flow analysis | implemented |
| `lib/ir/belief_network.ex` | `IR.BeliefNetwork` | IR | Belief propagation graph | implemented |
| `lib/ir/evidence.ex` | `IR.Evidence` | IR | Confidence + provenance + lineage (`derive_from/2`:319) | implemented |
| `lib/ir/hypothesis.ex` | `IR.Hypothesis` | IR | Bayesian posterior, status, evidence_ids | implemented |
| `lib/pvm/program.ex:41` | `PVM.Program` | BC | Bytecode container (instructions + registers + parallel_groups) | implemented |
| `lib/pvm/instruction.ex:85` | `PVM.Instruction` | BC | 50 opcodes, 4 categories | partial (12/50 dispatched) |
| `lib/pvm/compiler.ex:46` | `PVM.Compiler` | CC | IR.Case→bytecode: Kahn topo-sort, parallel groups, register alloc | implemented |
| `lib/pvm/executor.ex:67` | `PVM.Executor` | RT | `execute/1` (:67) + fetch-decode-execute loop (`execute_loop` :118, dispatch :171) | partial (handlers stubbed) |
| `lib/pvm/runtime.ex:36` | `PVM.Runtime` | RT | State: registers, instruction_pointer, audit_trail, status | implemented |
| `lib/pvm/scheduler.ex` | `PVM.Scheduler` | RT | GenServer; fifo/priority/fair/work_stealing/priority_fair | implemented |
| `lib/pvm/state_manager.ex` | `PVM.StateManager` | RT | ETS+GenServer hybrid, snapshot, metrics | implemented |
| `lib/pvm/tracer.ex` | `PVM.Tracer` | RT | step_trace, fault detection, replay | implemented |
| `lib/pvm/checkpoint.ex` | `PVM.Checkpoint` | RT | full/incremental/compressed; memory/dets/external | implemented |
| `lib/pvm/circuit_breaker.ex` | `PVM.CircuitBreaker` | RT | closed/open/half_open | implemented |
| `lib/pvm/cost_model.ex` | `PVM.CostModel` | RT | time/tokens/api/memory/network/USD estimate | implemented |
| `lib/pvm/type_system.ex` | `PVM.TypeSystem` | RT | scalar/collection/specialized + UnionType | implemented |
| `lib/pvm/mcp_bridge.ex` | `PVM.MCPBridge` | LLM | Category A/B opcode handlers | partial (NOT called by executor) |
| `lib/llm/mcp_integration.ex:1` | `LLM.MCPIntegration` | LLM | `:mcp_call` → JSON-RPC HTTP to MCP server | implemented |
| `lib/llm/ir_generator.ex:213` | `LLM.IRGenerator` | LLM | NL → IR.Case (LLM, refinement loop) | implemented |
| `lib/llm/osint_ir_generator.ex` | `LLM.OsintIRGenerator` | LLM | OSINT params → IR.Case (programmatic) | implemented |
| `lib/ir_pipeline.ex:295` | `IRPipeline` | RT | `execute_ir_case/1`, `execute_from_intent/2` | implemented |
| `lib/ir_pipeline/blackboard_adapter.ex` | `IRPipeline.BlackboardAdapter` | ST | IR.Case → ETS blackboard, indexed | implemented |
| `lib/pvm/graph_memory.ex` | `PVM.GraphMemory` | ST/RT | 3-tier belief cache (hot/warm/cold) | partial (persistence unclear) |
| `lib/prismatic_ir_pvm/schemas/ir_case.ex` | `…Schemas.IRCase` | ST | PostgreSQL `ir_cases` (JSONB nodes/edges) | implemented |
| `lib/prismatic_ir_pvm/schemas/pvm_program.ex` | `…Schemas.PVMProgram` | ST | PostgreSQL `pvm_programs` (JSONB instructions) | implemented |
| `lib/prismatic_ir_pvm/mycelium_integration.ex` | `…MyceliumIntegration` | RT | PubSub agent allocation (NOT storage) | implemented |
| `lib/darwinization/mendel/genome_compressor.ex` | `…GenomeCompressor` | ST | IR genome compression for GA | partial |
| `lib/mix/tasks/ir.lint.ex:66` | `Mix.Tasks.Ir.Lint` | CC | `mix ir.lint` | implemented |
| `lib/mix/tasks/pvm.estimate.ex` | `Mix.Tasks.Pvm.Estimate` | RT | `mix pvm.estimate` | implemented |
| `lib/mix/tasks/pvm.benchmark.ex:55` | `Mix.Tasks.Pvm.Benchmark` | TST | `mix pvm.benchmark` | implemented |
| `lib/mix/tasks/pvm.baseline.ex:49` | `Mix.Tasks.Pvm.Baseline` | TST | `mix pvm.baseline` | implemented |
| `test/` (279 `.exs`) | — | TST | pvm/, ir/, property/ (~130), integration/, benchmarks/ | partial coverage of stubs |

## Other apps — IR-like representations

| Path | Module | Layer | Note | Maturity |
|---|---|---|---|---|
| `apps/prismatic_core/lib/ep_run/ir.ex:288` | `IR.V1` (+ `IRNode.V1`:14, `IREdge.V1`:155) | IR* | Epistemic reasoning graph (query/evidence/synthesis) — DIFFERENT domain | implemented |
| `apps/prismatic_core/lib/ep_run/ep_run.ex:22` | `EpRun.V1` | IR* | Epistemic session container holding IR.V1 | implemented |
| `apps/prismatic_core/lib/prismatic/decision.ex:41` | `Prismatic.Decision` | IR* | 6-stage decision pipeline contract (~4,578 audit violations) | implemented |
| `apps/prismatic_core/lib/prismatic/decision_pipeline.ex` | `Prismatic.DecisionPipeline` | RT | Pipeline orchestrator | implemented |
| `apps/prismatic/lib/prismatic/orchestration/canonical/ir_case.ex:43` | `Orchestration.Canonical.IRCase` | IR* | Orchestration bridge → compiles to HIR/LIR | implemented |
| `apps/prismatic/lib/prismatic/orchestration/canonical/pvm_plan.ex:40` | `Orchestration.Canonical.PVMPlan` | IR* | Job-level plan → PVM.Program | implemented |
| `apps/prismatic/lib/prismatic/llm/ir/v2.ex:131` | `Prismatic.LLM.IR.V2` | IR* | Society-layer multi-agent coordination IR | implemented |
| `apps/prismatic/lib/prismatic/investigations/ir/case_ir.ex:37` | `Investigations.IR.CaseIR` | IR* | Entity-extraction IR (isolated) | implemented |
| `apps/prismatic/lib/prismatic/formal/epistemic_ir.ex:38` | `Prismatic.Formal.EpistemicIR` | IR* | Formal verification node (Trinity Bridge) | implemented |
| `apps/prismatic/lib/prismatic/orchestrator/workflow.ex:55` | `Prismatic.Orchestrator.Workflow` | RT | Runtime YAML workflow (NOT compiler IR) | implemented |
| `apps/prismatic/lib/prismatic/ir/packet.ex:85` | `Prismatic.IR.Packet` | — | **MISLEADING**: "IR" = Internal Routing, not an IR dialect | implemented |
| `apps/prismatic_claude/lib/prismatic_claude/session_context/ir_generator.ex:1` | `…SessionContext.IRGenerator` | LLM | Session markdown → IR.Case | implemented |

## MCP exposure: `apps/prismatic_mcp/`

| Path | Module | Tools | Maturity |
|---|---|---|---|
| `lib/prismatic/mcp/tools/pvm_execution.ex` | `…Tools.PvmExecution` | 9: pvm.compile/validate/execute/execute_with_mcp/step/status/registers/trace/estimate | implemented (runtime module guard) |
| `lib/prismatic/mcp/tools/ir_pipeline.ex` | `…Tools.IrPipeline` | 10: ir.execute/execute_workflow/compile_*/generate/generate_osint/create_workflow/workflow_status | implemented (runtime module guard) |
| `lib/prismatic/mcp/foundation.ex` | `…Foundation` | 17 platform/introspection tools | implemented |

## Web / REPL surface: `apps/prismatic_web/` + `apps/prismatic_ir_pvm_web/`

| Route (router.ex line) | Module | Shows | Auth | Maturity |
|---|---|---|---|---|
| `/admin/llm-pvm-repl` (1576) | `Admin.LlmPvmReplLive` | IR JSON, token savings, macro expansion, MCP mode | admin | partial-impl |
| `/hub/dd/decisions/runtime` (1297) | `DD.RuntimePipelineLive` | 10-stage reasoning trace, verdict, µs timings | auth | implemented |
| `/hub/playground` (1497) | `CognitivePlaygroundLive` | 4 panels; viz hooks are stubs; blackboard stream real | auth | partial |
| `/hub/ops/cognitive` (1468) | `Ops.CognitiveOpsLive` | — | auth | inferred |
| `prismatic_ir_pvm_web /workflows /executions` | `WorkflowLive`, `ExecutionLive` | tables; ALWAYS EMPTY (random UUID tenant bug, workflow_live/index.ex:215) | none | partial (broken) |

## Docs

| Path | Status |
|---|---|
| `apps/prismatic_ir_pvm/CLAUDE.md` | Broadly accurate (modules match tree); claims 170 modules / ~78k LOC |
| `docs/architecture/IR_PVM_3.0_ROADMAP.md` | Partially stale (some "gaps" now filled: cost_model, adaptive, checkpoint exist) |
| `apps/prismatic_ir_pvm_web/CLAUDE.md` | **STALE/FABRICATED**: claims routes `/ir-pvm*` + `IrPvmLive` that DO NOT EXIST |
