# Runtime Model — Prismatic Virtual Machine

> 🇨🇿 Exekuční model PVM. Vše v `apps/prismatic_ir_pvm/lib/pvm/`. Maturita značená inline.

## Runtime state (`lib/pvm/runtime.ex:36`)

```elixir
defstruct [:program, :registers, :instruction_pointer, :audit_trail,
           :errors, :metadata, :started_at, :completed_at, :status]
```

- `registers`: mapa `reg_key => value` — register file VM.
- `instruction_pointer`: integer index do `program.instructions`.
- `status`: `:pending | :running | :completed | :failed`.
- API: `new/1`, `start/1`, `complete/1`, `fail/2`, `get_register/2`, `set_register/3`, `advance_pointer/1`, `current_instruction/1`, `log_event/2`, `stats/1`.

## Execution context & loop (`lib/pvm/executor.ex:67, 118`)

Skutečná **fetch-decode-execute smyčka**:

```elixir
defp execute_loop(runtime, opts) do
  case Runtime.current_instruction(runtime) do
    {:ok, instruction} ->
      case execute_instruction(runtime, instruction, opts) do
        {:ok, updated} -> updated |> Runtime.advance_pointer() |> execute_loop(opts)
        {:error, reason} -> {:error, "Instruction #{instruction.id} failed: #{reason}"}
      end
    {:error, :end_of_program} -> {:ok, runtime}
  end
end
```

Dispatch: `dispatch_instruction_impl/3` (:171, unknown-opcode guard :185) `case op do …`. **Maturita: partial** —
loop a register file reálné; 6 core handlerů simuluje, 38 opcodů bez handleru.

## Scheduler (`lib/pvm/scheduler.ex`) — implemented

- GenServer. Strategie: `:fifo | :priority | :fair | :work_stealing | :priority_fair` (default).
- Submoduly: `FairScheduler`, `PreemptionManager`, `PriorityQueue`, `SchedulerStats`, `Adaptive`, `CostBudget`, `StrategySelector`.
- API: `schedule/3`, `schedule_batch/3`, `next/2`, `complete/3`, `register_worker/3`, `steal_work/3`, `set_strategy/2`.
- Work-stealing přes Erlang `:queue`; starvation prevention periodickým priority boostem.

## State manager (`lib/pvm/state_manager.ex`) — implemented

- ETS + GenServer hybrid. Cíl: <1μs read (direct ETS), <5μs write (GenServer coord) — aspirační, dle benchmarků.
- Submoduly: `Cache`, `Metrics`, `Snapshot`.

## Checkpointing (`lib/pvm/checkpoint.ex`) — implemented

- GenServer. Typy: `:full | :incremental | :compressed`. Backendy: `:memory` (ETS), `:dets`, `:external`.
- API: `create/2`, `restore/1`, `list_checkpoints/1`.

## Circuit breaker (`lib/pvm/circuit_breaker.ex`) — implemented

- GenServer, stavy `:closed | :open | :half_open`. Config: `failure_threshold`, `recovery_timeout`, `success_threshold`, `health_check_interval`, `max_retry_delay`.
- Používá `PrismaticCore.InvariantAnnotation` s deklarovanými invarianty.

## Type system (`lib/pvm/type_system.ex`) — implemented

- `scalar_type`: integer/float/string/boolean/atom/binary.
- `collection_type`: `{:list, t}`, `{:map, k, v}`, `{:tuple, [t]}`.
- `specialized_type`: html_document/json_object/csv_data/xml_document/http_response/websocket_connection/file_handle.
- `UnionType`. API: `infer_instruction_type/2`, `check_program/1`, `validate_register_types/2`.

## Cost model (`lib/pvm/cost_model.ex`) — implemented

- `Estimate`: `[:time_ms, :llm_tokens, :api_calls, :memory_bytes, :network_bytes, :financial_usd, :confidence, :breakdown]`.
- API: `estimate_instruction/1`, `estimate_program/1`, `breakdown_by_category/1`.
- Volán při kompilaci: `PVM.Compiler.attach_cost_estimate/1` (compiler.ex:~289).

## Tracer (`lib/pvm/tracer.ex`) — implemented

- step_trace: `step_id`, `instruction_id`, `op`, `status`, `inputs`, `outputs`, `duration_ms`, `fault`, `timestamp`, `metadata`.
- Fault detection, replay, determinism verification (claimed). Telemetry `[:prismatic_ir_pvm, …]`.

## Graph memory (`lib/pvm/graph_memory.ex`) — partial

- 3-tier: hot (`belief_cache` in-process map), warm (`warm_store`), cold (`cold_store_path` filesystem).
- LRU + frequency eviction. Linked k `belief_network_id` (IR.BeliefNetwork).
- **Persistence mezi exekucemi není ve viditelném kódu wired** → partial.

## Parallel execution

- Compiler detekuje `parallel_groups` (`PVM.Compiler.detect_parallel_groups`); `PVM.ParallelExecutor` (zmíněn v roadmapu). Instrukce `parallel_begin/end` ohraničují skupiny.

## Provider interactions & MCP bridge

- `:mcp_call` → `LLM.MCPIntegration.execute/2` → JSON-RPC POST `<endpoint>/jsonrpc` přes `Req` (retry `:transient`, max_retries 2, timeout z `node.constraints.timeout_ms` default 30s). **implemented**.
- `:call_tool` → stub (jen `mcp_enabled: true`). **simulated**.
- `PVM.MCPBridge` (Cat A/B handlery) **není volán z executoru** → orphaned. Viz [pvm-isa-draft.md](pvm-isa-draft.md).

## Failure / retry semantics

- Instrukce error → `execute_loop` přeruší s `{:error, "Instruction #{id} failed"}`.
- Circuit breaker chrání externí volání (MCP). Checkpoint umožňuje restore po pádu.
- Retry je na úrovni MCP (`Req` retry); opcody `retry_logic`/`timeout_handle` (Cat A) nejsou implementované.

## Persistence (storage)

- PostgreSQL: `ir_cases` (JSONB nodes/edges), `pvm_programs` (JSONB instructions), `executions`. Stores: `CaseStore`, `ProgramStore`, `ExecutionStore`.
- ETS blackboard: `IRPipeline.BlackboardAdapter` (indexed by complexity/domain/size).
- KuzuDB: **DISABLED in production** (GLIBC 2.38 vs 2.36; fallback JSON).
- Mycelium: PubSub agent allocation, **ne storage**.

## Runtime maturity summary

| Subsystem | Maturita |
|---|---|
| Dispatch loop + register file | implemented |
| Instruction semantics (core) | simulated (6/12) |
| Instruction semantics (A/B/C) | missing (38/50) |
| Scheduler / StateManager / Tracer / Checkpoint / CircuitBreaker / CostModel / TypeSystem | implemented |
| GraphMemory persistence | partial |
| MCP (:mcp_call) | implemented |
| Storage (PostgreSQL/ETS) | implemented |
