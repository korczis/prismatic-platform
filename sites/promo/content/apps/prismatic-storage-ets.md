+++
title = "Prismatic Storage ETS"
weight = 36
[extra]
icon = "circle-stack"
color = "yellow"
description = "ETS-backed storage adapter for high-performance in-memory data access"
category = "Storage"
files = "95"
status = "Production"
+++

## Overview

[Prismatic Storage](@/glossary/prismatic-storage.md) [ETS](@/glossary/ets.md) implements the platform's storage adapter [protocol](@/glossary/protocol.md) using Erlang Term Storage (ETS). It provides microsecond-latency data access for hot data, caches, session state, and high-throughput workloads that demand the lowest possible read and write latency across the platform.

Because ETS tables are native to the [BEAM](@/glossary/beam.md) virtual machine, data is stored as raw Erlang terms with zero serialization overhead. This makes ETS the fastest storage option in the Prismatic ecosystem -- reads complete in single-digit microseconds regardless of value complexity, and concurrent read access scales linearly with available CPU cores. The adapter manages table lifecycle through [OTP](@/glossary/otp.md) supervision, monitors memory consumption with configurable thresholds, and provides optional disk persistence for crash recovery.

Prismatic Storage ETS serves as the L1 (first-level) cache in the platform's multi-level caching hierarchy, with [Redis](@/apps/prismatic-storage-redis.md) functioning as L2 and [PostgreSQL](@/apps/prismatic-storage-ecto.md) as the durable persistence layer.

## Architecture

```
Application Code
       |
  PrismaticStorageCore Behaviour (Protocol)
       |
  ETS Adapter
       |
  +----+----+----+
  |         |         |
Table     Memory    Persistence
Lifecycle Monitor   Manager
(Supervisor)  (GenServer)  (GenServer)
  |         |         |
ETS Tables  Alerts    DETS Backup
```

Each logical data namespace (cache, sessions, entities) maps to a separate ETS table with its own configuration for table type, access mode, and TTL policy. The Table Lifecycle [supervisor](@/glossary/supervisor.md) ensures tables are recreated after process crashes, and the Memory Monitor [GenServer](@/glossary/genserver.md) enforces memory budgets by evicting expired or least-recently-used entries when consumption exceeds thresholds.

## Key Features

### Performance
- Microsecond read/write latency with zero garbage collection pressure
- Concurrent read access using `:read_concurrency` optimization
- Write serialization through the owning process with `:write_concurrency` for parallel writes
- No serialization overhead -- Erlang terms stored natively in BEAM memory
- Compressed table support to reduce memory footprint for large datasets

### Management
- Automatic table lifecycle managed under OTP [supervision tree](@/glossary/supervision-tree.md)s
- Memory usage monitoring with configurable warning and critical thresholds
- Configurable table types: `:set`, `:ordered_set`, `:bag`, and `:duplicate_bag`
- Automatic TTL-based cleanup with periodic sweep processes
- Named table [registry](@/glossary/registry-otp.md) for discoverable cross-module access

### Persistence
- Optional disk backup on graceful application shutdown
- Periodic snapshot to DETS for durability without sacrificing read performance
- Recovery from disk snapshots on startup for warm cache restoration
- DETS fallback mode for datasets that must survive process restarts

## Usage

```elixir
# Store a value with TTL via the adapter protocol
PrismaticStorageEts.put(:cache, "entity:123", entity_data,
  ttl: :timer.minutes(5)
)

# Retrieve a cached value
{:ok, value} = PrismaticStorageEts.get(:cache, "entity:123")
# => {:ok, %Entity{id: "123", type: :domain, ...}}

# Pattern matching queries across a table
{:ok, results} = PrismaticStorageEts.match(:entities, %{type: :domain})
# => {:ok, [%Entity{type: :domain, name: "example.com"}, ...]}

# Atomic counter increment for rate limiting
PrismaticStorageEts.update_counter(:rate_limits, "api:user:42", 1)

# Memory status for a namespace
{:ok, stats} = PrismaticStorageEts.memory_stats(:cache)
# => {:ok, %{entries: 15_420, memory_bytes: 2_340_000, utilization: 0.47}}
```

## Integration Points

The ETS adapter is consumed by nearly every application in the umbrella. [Prismatic HAWKEYE](@/apps/prismatic-hawkeye.md) stores visitor session profiles in ETS for sub-microsecond [risk score](@/glossary/risk-score.md) retrieval. [Prismatic Auth](@/apps/prismatic-auth.md) maintains active sessions and rate limiter state in ETS tables. The [Prismatic API](@/apps/prismatic-api.md) endpoint registry is ETS-backed for lock-free concurrent reads during request dispatch. [Prismatic Mycelial Nx](@/apps/prismatic-mycelial-nx.md) caches [inference](@/glossary/inference.md) results in ETS to avoid redundant GPU computations.

## Related Components

- [Prismatic Storage Core](@/apps/prismatic-storage-core.md) -- Adapter protocol definition
- [Prismatic Storage Redis](@/apps/prismatic-storage-redis.md) -- L2 distributed cache layer
- [Prismatic Storage Ecto](@/apps/prismatic-storage-ecto.md) -- Durable PostgreSQL persistence
- [Prismatic Telemetry](@/apps/prismatic-telemetry.md) -- Storage operation [metrics](@/glossary/metrics.md)

## Related Agents

- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Ensures ETS adapter conforms to the PrismaticStorageCore protocol contract
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews ETS table topology and memory management strategies
- [Elixir Architect](@/agents/elixir-architect.md) -- Validates OTP supervision patterns for ETS table ownership

## Related Capabilities

- [Cross-Domain Flexibility](@/capabilities/cross-domain-flexibility.md) -- ETS adapter serves as the universal L1 cache across all platform domains
- [Quality Gates](@/capabilities/quality-gates.md) -- Contract tests verify adapter protocol compliance before deployment
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Storage operation metrics emitted for performance monitoring
