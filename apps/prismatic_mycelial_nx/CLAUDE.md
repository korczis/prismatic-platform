# CLAUDE.md - Prismatic Mycelial NX

**Version**: 0.1.0
**Status**: Beta
**Domain**: Infrastructure
**App Type**: Library

---

## Quick Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Main platform documentation |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |
| **Knowledge** | [KNOWLEDGE_INDEX.md](../../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview |
| [CLAUDE.md](./CLAUDE.md) | Development guide (this file) |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |

---

## Overview

`prismatic_mycelial_nx` provides a next-generation pipeline framework inspired by biological mycelial networks, enabling distributed data processing with intelligent routing and caching.

### Purpose

- **Graph-Based Execution** - DAG-based pipeline definition and execution
- **Intelligent Caching** - Smart cache invalidation and persistence
- **Flow Integration** - Seamless integration with Elixir Flow
- **Broadway Integration** - High-throughput event processing
- **Metaprogramming** - DSL for pipeline definition
- **Distributed Execution** - Cross-node pipeline coordination

---

## Architecture

### Directory Structure

```
apps/prismatic_mycelial_nx/
├── lib/
│   ├── prismatic_mycelial_nx.ex       # Main module
│   └── prismatic_mycelial_nx/
│       ├── application.ex             # OTP Application
│       ├── core/
│       │   ├── protocols/             # Core protocols
│       │   └── behaviours/            # Core behaviours
│       ├── graph/
│       │   └── engine.ex              # DAG execution
│       ├── cache/
│       │   └── manager.ex             # Cache management
│       ├── flow/
│       │   └── integration.ex         # Flow integration
│       ├── broadway/
│       │   └── integration.ex         # Broadway integration
│       └── meta/
│           └── dsl.ex                 # Pipeline DSL
├── test/
└── mix.exs
```

### Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticMycelialNx` | Main API |
| `PrismaticMycelialNx.Graph.Engine` | DAG execution |
| `PrismaticMycelialNx.Cache.Manager` | Caching |
| `PrismaticMycelialNx.Flow.Integration` | Flow pipelines |
| `PrismaticMycelialNx.Meta.DSL` | Pipeline DSL |

---

## API Reference

### Pipeline Definition

```elixir
defmodule MyPipeline do
  use PrismaticMycelialNx.Pipeline

  step :fetch, fn input ->
    {:ok, fetch_data(input)}
  end

  step :transform, fn data ->
    {:ok, transform(data)}
  end

  step :store, fn data ->
    {:ok, store_data(data)}
  end

  flow :main, [:fetch, :transform, :store]
end
```

### Pipeline Execution

```elixir
# Execute pipeline
{:ok, result} = PrismaticMycelialNx.execute(MyPipeline, %{source: "data.csv"})

# With caching
{:ok, result} = PrismaticMycelialNx.execute(MyPipeline, input,
  cache: true,
  cache_ttl: :timer.hours(1)
)

# Parallel execution
{:ok, results} = PrismaticMycelialNx.parallel_execute(MyPipeline, inputs,
  max_concurrency: 10
)

# Stream execution
stream = PrismaticMycelialNx.stream_execute(MyPipeline, input_stream)
```

### Graph Operations

```elixir
# Get pipeline graph
graph = PrismaticMycelialNx.Graph.get(MyPipeline)

# Visualize graph
PrismaticMycelialNx.Graph.visualize(graph, format: :mermaid)

# Validate graph
{:ok, :valid} = PrismaticMycelialNx.Graph.validate(graph)
```

---

## Core Protocols

| Protocol | Purpose |
|----------|---------|
| `Sampleable` | Sample generation |
| `Statistical` | Statistical operations |
| `Transformable` | Data transformation |
| `Composable` | Pipeline composition |
| `Streamable` | Streaming support |
| `Inspectable` | Debugging and inspection |

---

## Dependencies

### Internal Dependencies

```elixir
{:prismatic_core, in_umbrella: true}
```

### External Dependencies

```elixir
{:flow, "~> 1.2"}
{:broadway, "~> 1.0"}
{:gen_stage, "~> 1.2"}
{:phoenix_pubsub, "~> 2.1"}
{:jason, "~> 1.4"}
{:telemetry, "~> 1.2"}
```

---

## Configuration

```elixir
config :prismatic_mycelial_nx,
  # Execution settings
  default_timeout: 30_000,
  max_concurrent_pipelines: 100,

  # Cache settings
  default_cache_ttl: :timer.hours(1),
  cache_backend: :ets,

  # Telemetry
  telemetry_enabled: true
```

---

## Testing

```bash
# Run all tests
cd apps/prismatic_mycelial_nx && mix test

# Run with coverage
mix test --cover

# Property tests
mix test.property

# Unit tests
mix test.unit

# Integration tests
mix test.all

# Benchmarks
mix benchmark
```

---

## Quality Requirements

```bash
mix compile --warnings-as-errors --force
mix credo --strict
mix quality.gates
mix dialyzer
mix test
```

---

## Related Documentation

- **[App README](./README.md)** - User-facing documentation
- **[Core](../prismatic_core/CLAUDE.md)** - Core utilities
- **[Platform CLAUDE.md](../../CLAUDE.md)** - Platform documentation

---

**Template Version**: 2.0.0
**Doctrine**: [No Mercy No Doubts](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
