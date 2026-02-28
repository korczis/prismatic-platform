# behaviour/ - Core Behaviour Contracts

Canonical behaviour definitions that all platform implementations must satisfy. These define the contracts for the three fundamental platform domains.

## Modules

| Module | Purpose |
|--------|---------|
| `agent.ex` | `PrismaticCore.Behaviour.Agent` -- contract for all platform agents (530+) |
| `llm.ex` | `PrismaticCore.Behaviour.LLM` -- contract for LLM provider integrations |
| `storage.ex` | `PrismaticCore.Behaviour.Storage` -- contract for all storage adapters (ETS, Ecto, Meilisearch, KuzuDB) |

## Agent Behaviour

Required callbacks:

- `start_link/1` -- Start the agent process
- `handle_task/2` -- Execute a task
- `get_capabilities/1` -- List agent capabilities
- `health_check/1` -- Check agent health
- `get_status/1` -- Get current status

Optional: `coordinate/3`, `delegate/3`

## LLM Behaviour

Required callbacks:

- `chat/3` -- Synchronous chat completion
- `stream/3` -- Streaming chat completion
- `embed/2` -- Text embedding
- `health_check/1` -- Provider health check
- `list_models/1` -- Available models

## Storage Behaviour

Required callbacks:

- `get/2`, `put/3`, `delete/2`, `exists?/2`
- `get_batch/2`, `put_batch/2`, `delete_batch/2`
- `health_check/1`, `stats/1`

## Design Principle

These behaviours are the thinnest possible contracts. They define **what** implementations must do, never **how**. Business logic belongs in the implementations, not here.
