# CLAUDE.md - Prismatic Blackboard

## Overview

`prismatic_blackboard` implements the blackboard architecture pattern - a shared knowledge repository enabling loosely-coupled components to collaborate through a common data structure.

## Purpose

- **Shared State** - Central repository for multi-agent collaboration
- **Event-Driven** - Publish/subscribe pattern for state changes
- **Knowledge Sources** - Independent components contribute knowledge
- **Control Shell** - Orchestrate knowledge source activation
- **Concurrent Access** - Thread-safe read/write operations

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticBlackboard` | Main API |
| `PrismaticBlackboard.Server` | GenServer state management |
| `PrismaticBlackboard.KnowledgeSource` | Component behaviour |
| `PrismaticBlackboard.ControlShell` | Orchestration logic |

## Usage

```elixir
# Start blackboard
{:ok, pid} = PrismaticBlackboard.start_link(name: :investigation)

# Write to blackboard
:ok = PrismaticBlackboard.write(:investigation, :findings, %{
  source: "web_crawler",
  data: %{urls: ["http://example.com"]}
})

# Read from blackboard
{:ok, findings} = PrismaticBlackboard.read(:investigation, :findings)

# Subscribe to changes
:ok = PrismaticBlackboard.subscribe(:investigation, :findings)
# Receive: {:blackboard_update, :findings, new_value}

# Query multiple keys
{:ok, state} = PrismaticBlackboard.query(:investigation, [:findings, :entities])
```

## Architecture Pattern

```
┌─────────────────────────────────────────┐
│              Control Shell               │
│         (Orchestration Logic)           │
└────────────────┬────────────────────────┘
                 │
┌────────────────▼────────────────────────┐
│              Blackboard                  │
│         (Shared Knowledge)              │
└─┬──────────┬──────────┬──────────┬─────┘
  │          │          │          │
┌─▼──┐    ┌──▼─┐    ┌───▼┐    ┌───▼┐
│ KS1│    │ KS2│    │ KS3│    │ KS4│
└────┘    └────┘    └────┘    └────┘
  Knowledge Sources (Independent Components)
```

## Dependencies

- `prismatic_core` - Core utilities
- `phoenix_pubsub` - Event broadcasting

## Testing

```bash
cd apps/prismatic_blackboard
mix test
```

## Configuration

```elixir
config :prismatic_blackboard,
  default_ttl: :infinity,
  max_entries: 10_000,
  pubsub: Prismatic.PubSub
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
