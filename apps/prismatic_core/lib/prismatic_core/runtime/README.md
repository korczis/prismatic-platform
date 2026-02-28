# runtime/ - Runtime Adapter

Lightweight runtime adapter for MCP orchestration and step tracking, designed to break circular dependencies.

## Modules

| Module | Purpose |
|--------|---------|
| `adapter.ex` | `Prismatic.Runtime.Adapter` -- step lifecycle tracking (enqueued, started, completed, failed) via debug logging |

## API

```elixir
Prismatic.Runtime.Adapter.step_enqueued(agent_id, execution_id, step_id, params)
Prismatic.Runtime.Adapter.step_started(agent_id, execution_id, step_id)
Prismatic.Runtime.Adapter.step_completed(agent_id, execution_id, step_id, result)
Prismatic.Runtime.Adapter.step_failed(agent_id, execution_id, step_id, error)
```

## Design Rationale

This is intentionally minimal -- debug logging only. A complex implementation would create circular dependencies between `prismatic_core` and `prismatic_mcp`. The interface exists so consuming apps can call it uniformly; the implementation stays lightweight.
