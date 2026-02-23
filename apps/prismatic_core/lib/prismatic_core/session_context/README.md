# session_context/ - Session IR/PVM Bridge

Bridge between session context persistence and the IR/PVM (Intermediate Representation / Prismatic Virtual Machine) execution pipeline.

## Modules

| Module | Purpose |
|--------|---------|
| `ir_bridge.ex` | Standalone IR/PVM integration operating on plain maps (no database dependency) |

## Purpose

Acts as the integration point between:

- **Session context state** (map-based, persisted to `.claude/session-context/`)
- **IR/PVM execution pipeline** (reasoning graph construction and execution)
- **Agent coordination** (orchestration state tracking)

## State Structure

```elixir
%{
  "status" => "initialized" | "running" | "completed" | "failed",
  "reasoning_phase" => "startup" | "ir_construction" | "pvm_execution" | ...,
  "current_state" => %{
    "graph" => %{"nodes" => [...], "edges" => [...]},
    "runtime" => %{"registers" => %{}, "instruction_pointer" => 0},
    "execution_depth" => 0
  }
}
```

## Features

- Reasoning state persistence and restoration
- IR execution progress tracking with telemetry
- Execution trace management with chronological timeline
- Graph snapshots and checkpoints with rollback capability
- Audit export and serialization validation
