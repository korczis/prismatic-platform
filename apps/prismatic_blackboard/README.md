# PrismaticBlackboard

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

Shared knowledge repository implementing the blackboard architecture pattern for multi-agent collaboration and loosely-coupled component coordination.

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

PrismaticBlackboard implements the classic blackboard architecture pattern - a shared knowledge repository enabling loosely-coupled components to collaborate through a common data structure. It serves as the central coordination mechanism for multi-agent systems and complex problem-solving workflows.

## Key Features

- **Shared State** - Central repository for multi-agent collaboration
- **Event-Driven** - Publish/subscribe pattern for state changes
- **Knowledge Sources** - Independent components contribute knowledge
- **Control Shell** - Orchestrate knowledge source activation
- **Concurrent Access** - Thread-safe read/write operations
- **TTL Support** - Time-based data expiration

## Quick Start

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

## Architecture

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

## Configuration

```elixir
config :prismatic_blackboard,
  default_ttl: :infinity,
  max_entries: 10_000,
  pubsub: Prismatic.PubSub
```

## Testing

```bash
cd apps/prismatic_blackboard
mix test
```

## Dependencies

- `prismatic_core` - Core utilities
- `phoenix_pubsub` - Event broadcasting

## AIAD Integration

This application provides the **shared knowledge coordination layer** for the AIAD ecosystem, enabling multi-agent collaboration.

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **blackboard-coordinator** | Knowledge orchestration | Strategic |
| **knowledge-source-manager** | Component coordination | Domain Expertise |
| **state-synchronizer** | Cross-agent state sync | Tactical |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/orchestrate` | Multi-agent orchestration |
| `/investigate` | Investigation workflows |
| `/connect` | Multi-instance coordination |

### Doctrine Compliance

**NO MERCY, NO DOUBTS** doctrine enforcement:
- Knowledge updates must be atomic
- Subscriptions must deliver reliably
- Concurrent access must be thread-safe
- State consistency must be maintained

---

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Prismatic Agents](../prismatic_agents/README.md)** - Agent runtime
- **[Storage Core](../prismatic_storage_core/README.md)** - Foundation layer

---

_PrismaticBlackboard provides the shared knowledge infrastructure that enables sophisticated multi-agent collaboration patterns._
