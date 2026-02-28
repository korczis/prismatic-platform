# agent/ - Agent Metadata Storage

ETS-backed metadata storage for the platform's agent ecosystem.

## Modules

| Module | Purpose |
|--------|---------|
| `metadata.ex` | `PrismaticCore.Agent.Metadata` -- idempotent ETS table for agent metadata with race-condition-safe initialization |

## Design

- **Self-healing**: Table auto-created on first access if missing
- **Warning deduplication**: Logs table creation warning only once per process lifetime
- **Concurrency-safe**: Uses `:ets.whereis/1` + `Process.get/1` for thread-safe lazy init

## API

```elixir
PrismaticCore.Agent.Metadata.put(:agent_id, %{name: "osint-scanner", status: :active})
PrismaticCore.Agent.Metadata.get(:agent_id)
# => %{name: "osint-scanner", status: :active}
```

## Table Lifecycle

- Created lazily on first read/write
- Not persisted across VM restarts (ETS is in-memory)
- Runtime deletion triggers transparent recreation
