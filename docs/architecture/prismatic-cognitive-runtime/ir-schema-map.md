# IR Schema Map — Prismatic Cognitive Runtime

> 🇨🇿 Kanonická mapa struktur jednotlivých vrstev. defstruct pole + sémantika. Zdroj: kód
> v `apps/prismatic_ir_pvm/`. Pole jsou citována z reálných `defstruct`.

## HIR — High-Level IR (`lib/hir/workflow.ex:80`)

**Účel**: zachytit záměr (goal) a strategii; žádná execution sémantika.

```elixir
defstruct [:id, :version, :goal, :description, :strategy,
           :constraints, :inputs, :outputs, :metadata, :created_at]
@enforce_keys [:id, :version, :goal, :strategy, :inputs, :outputs]
```

- `goal`: String, user intent (min 10 znaků).
- `strategy`: atom — `:quick | :comprehensive | :targeted | :stealth | :cost_optimized | :time_optimized | :quality_optimized | :custom`.
- `constraints`: `%{max_cost_usd, max_time_ms, required_confidence, max_depth, …}`.
- `inputs`/`outputs`: `[%{name, type: semantic_type, value, required}]` / `[%{name, type, description}]`.
- `metadata`: `%{author: :llm | :human, model, timestamp, tags, priority}` — **provenance start**.
- Transform rule: `HIR.Compiler.compile_to_mir/1` → `MIR.Plan`.

## MIR — Mid-Level IR (`lib/mir/plan.ex:91`)

**Účel**: normalizace na fáze a operace; cost estimation; kontrolní tok přes phases.

```elixir
defstruct [:id, :version, :hir_id, :strategy, :phases,
           :operations, :type_constraints, :cost_estimate, :metadata]
@enforce_keys [:id, :version, :hir_id, :strategy, :phases, :operations]
```

- `phases`: `[%{id, name, description, parallel: bool, required: bool}]` — **control-flow representation** (strategy-specific; `:comprehensive`→4, `:quick`→3).
- `operations`: `[%{id, phase, op: atom, inputs, outputs, type, cost_estimate, time_estimate_ms}]` — **dependency representation** přes inputs/outputs.
- `type_constraints`: `%{artifact_name => {:type, atom}}`.
- `cost_estimate`: `%{total_cost_usd, estimated_time_ms, operation_count, …}`.
- Context compression role: **žádná** (compression není v této vrstvě).
- Transform: `MIR.Compiler.compile_to_lir/1` → `LIR.Case`.

## LIR — Low-Level IR (`lib/lir/case.ex:73`)

**Účel**: execution-ready DAG; backend-independent; bridge na bytecode.

```elixir
# LIR.Case
defstruct [:id, :version, :created_at, :mir_id, :pilot_scenario, :metadata, :nodes, :edges, :outputs]
# LIR.Node
defstruct [:id, :kind, :name, :description, :op, :params, :inputs, :outputs, :constraints, :guards, :tags]
# LIR.Edge
defstruct [:from, :to, :artifacts, :kind, :conditions]
```

- Lowered operations: MIR operace → LIR.Node (Kahn topo-sort při downstream kompilaci).
- Execution readiness: ano, ale do bytecode jde přes shim `to_ir_case/1` (`lir/case.ex:136`).
- Bytecode mapping: nepřímé — `LIR.Case → IR.Case → PVM.Compiler`.

## IR — Canonical DAG (`lib/ir/case.ex:31`)

**Účel**: kanonická deklarativní forma (WHAT, ne HOW), konzumovaná `PVM.Compiler`.

```elixir
# IR.Case
defstruct [:case_id, :version, :created_at, :pilot_scenario, :metadata, :nodes, :edges, :outputs]
# IR.Node (lib/ir/node.ex:42)
defstruct [:id, :kind, :name, :description, :op, :params, :inputs, :outputs, :constraints, :guards, :tags]
# IR.Edge (lib/ir/edge.ex:36)
defstruct [:from, :to, :artifacts, :kind, :conditions]
```

- **Allowed node kinds**: `:input | :transform | :side_effect | :decision | :aggregate | :mcp_call`.
- **Allowed edge kinds**: `:data | :control`.
- **Metadata/provenance**: `metadata = %{author: :llm | :human, source, tags}` (shallow, case-level).
- **Uncertainty/evidence**: NENÍ na úrovni node. Bohaté confidence/provenance žije v
  **separátních** strukturách `IR.Evidence` a `IR.Hypothesis` (viz níže), které se **nepropisují**
  do node/instruction polí.
- Transform rule: `PVM.Compiler.compile/1` → `PVM.Program`.

### Provenance/uncertainty side-channel (NOT in node/instruction)

- `IR.Evidence` (`lib/ir/evidence.ex`): `confidence: float`, `quality: :high|:medium|:low|:unreliable`, `source_type`, `validation_status`, `parent_evidence_ids` (lineage), `derivation_method`. `derive_from/2` (:319).
- `IR.Hypothesis` (`lib/ir/hypothesis.ex`): `confidence` (Bayesian posterior), `status`, `aggregation_strategy: :naive_product|:bayesian_update|:expert_consensus`, `evidence_ids`.
- **Důsledek**: provenance je strukturálně bohatá, ale **stripped při IR→PVM kompilaci** (LIR/instrukce confidence pole nemají). Viz [gap-analysis.md](gap-analysis.md) G-PROV.

## PVM bytecode / instruction layer (`lib/pvm/program.ex:41`, `lib/pvm/instruction.ex:85`)

```elixir
# PVM.Program
defstruct [:id, :version, :source_ir_id, :compiled_at,
           :instructions, :registers, :parallel_groups, :resource_limits, :metadata]
# PVM.Instruction
defstruct [:op, :id, :node_id, :args, :inputs, :outputs, :metadata]
@enforce_keys [:op]   # instruction
```

- **Instruction format**: `op` (atom opcode), `args` (op-specific), `inputs`/`outputs` (register refs), `node_id` (back-link na IR.Node pro debug), `metadata`.
- **Operands**: registry — `inputs`/`outputs` odkazují na klíče v `Program.registers` mapě.
- **State interaction**: handler čte input registry, zapisuje output registry (`Runtime.get_register/2`, `set_register/3`).
- **Execution semantics**: viz [pvm-isa-draft.md](pvm-isa-draft.md). Jen 12 core opcodů má dispatch.
- **Tracing hooks**: `PVM.Tracer` step_trace per instrukce (`instruction_id`, `op`, `status`, `duration_ms`, `fault`).
- **Failure semantics**: handler vrací `{:error, reason}` → `execute_loop` přeruší s `"Instruction #{id} failed"`. Neznámý opcode → `{:error, "Unknown instruction opcode: #{op}"}`.

## Schema flow summary

```
HIR.Workflow ──(provenance start: metadata.author)──► MIR.Plan ──► LIR.Case ──► IR.Case
                                                                                  │
                            IR.Evidence / IR.Hypothesis  ──side-channel──┘ (NOT compiled in)
                                                                                  │
                                                              PVM.Program (no confidence fields)
```
