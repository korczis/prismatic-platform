+++
title = "Prismatic Storage Core"
weight = 73
[extra]
icon = "database"
color = "purple"
description = "Storage abstraction layer - traits, protocols, and adapter contracts"
category = "Storage"
files = "180"
status = "Production"
+++

## Overview

[Prismatic Storage](@/glossary/prismatic-storage.md) Core defines the storage abstraction layer used by all storage adapters in the Prismatic Platform. It provides [protocol](@/glossary/protocol.md) definitions, [behavior](@/glossary/behaviour.md) contracts, trait composition mechanisms, and shared utilities that ensure every storage backend -- [ETS](@/glossary/ets.md), [Ecto](@/glossary/ecto.md), [Redis](@/glossary/redis.md), [KuzuDB](@/glossary/kuzudb.md), [Meilisearch](@/glossary/meilisearch.md), [DuckDB](@/glossary/duckdb.md) -- presents a consistent interface to application code. The design draws inspiration from Rust's trait system, adapted for Elixir's dynamic capabilities with compile-time verification and runtime capability checking.

This application is the cornerstone of the platform's storage strategy: application code never interacts with a specific storage backend directly. Instead, it programs against the protocols and behaviors defined in Storage Core. This indirection enables backend-agnostic data access, multi-adapter query federation, runtime adapter switching, and comprehensive contract testing -- all without modifying a single line of application code. The trait composition system allows adapters to declare optional capabilities beyond the base CRUD contract, enabling the storage router to select optimal backends based on operation type and data characteristics.

Storage Core has zero external dependencies beyond the Elixir standard library, `jason` for JSON serialization, and `telemetry` for observability. This minimal dependency footprint is intentional -- the core abstraction layer must remain lightweight and stable since every storage adapter in the ecosystem depends on it. Property-based testing with `stream_data` and `propcheck` ensures that contract specifications are rigorously validated.

## Architecture

```
Application Code
       |
  PrismaticStorageCore Protocols + Behaviours
       |
  +----+----+----+----+----+----+
  |    |    |    |    |    |    |
 ETS  Ecto Redis Kuzu Meili Duck
  |    |    |    |    |    |    |
  +----+----+----+----+----+----+
       |
  Contract Test Suite (shared)
```

The architecture uses three complementary Elixir mechanisms to define the contract between application code and storage backends:

| Mechanism | Purpose | Enforcement |
|-----------|---------|-------------|
| **Protocol** | Polymorphic dispatch based on data type | Compile-time (protocol consolidation) |
| **Behaviour** | Required callback contract for adapters | Compile-time (`@callback` + Dialyzer) |
| **Trait** | Composable capability modules via `use` | Runtime (capability checking) |

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticStorageCore` | Main API and adapter registration |
| `PrismaticStorageCore.Application` | OTP Application entry point |
| `PrismaticStorageCore.Adapter` | Core adapter behaviour with CRUD callbacks |
| `PrismaticStorageCore.Storable` | Protocol for entity serialization to/from storage format |
| `PrismaticStorageCore.Traits.Queryable` | Optional trait for filter, sort, paginate operations |
| `PrismaticStorageCore.Traits.Transactional` | Optional trait for ACID transaction support |
| `PrismaticStorageCore.Traits.Batchable` | Optional trait for bulk insert/delete operations |
| `PrismaticStorageCore.Traits.Searchable` | Optional trait for full-text search with ranking |
| `PrismaticStorageCore.Traits.GraphTraversable` | Optional trait for graph traversal queries |
| `PrismaticStorageCore.Traits.Cacheable` | Optional trait for TTL-based caching |
| `PrismaticStorageCore.Traits.Subscribable` | Optional trait for change notifications |
| `PrismaticStorageCore.ContractTest` | Shared contract test suite for adapter verification |
| `PrismaticStorageCore.Health` | Trait system health monitoring |

## Configuration

```elixir
# Storage Core requires minimal configuration
# Adapters configure themselves; Core provides the contracts

# Optional telemetry configuration
config :prismatic_storage_core,
  telemetry_enabled: true,
  contract_test_timeout: 30_000
```

## API Reference

### Protocol Definitions

```elixir
# Storable protocol - every entity must implement
defprotocol PrismaticStorageCore.Storable do
  @spec to_storage(t()) :: {:ok, map()} | {:error, term()}
  def to_storage(entity)

  @spec from_storage(t(), map()) :: {:ok, t()} | {:error, term()}
  def from_storage(entity, data)

  @spec storage_key(t()) :: binary()
  def storage_key(entity)
end
```

### Behaviour Contracts

```elixir
# Storage adapter behaviour - every backend must implement
defmodule PrismaticStorageCore.Adapter do
  @callback get(table :: atom(), key :: binary()) :: {:ok, map()} | {:error, term()}
  @callback put(table :: atom(), key :: binary(), value :: map()) :: {:ok, map()} | {:error, term()}
  @callback delete(table :: atom(), key :: binary()) :: :ok | {:error, term()}
  @callback update(table :: atom(), key :: binary(), changes :: map()) :: {:ok, map()} | {:error, term()}
  @callback query(table :: atom(), opts :: keyword()) :: {:ok, [map()]} | {:error, term()}
  @callback batch_put(table :: atom(), entries :: [{binary(), map()}]) :: {:ok, integer()} | {:error, term()}
  @callback transaction(fun :: (-> term())) :: {:ok, term()} | {:error, term()}
end
```

### Trait Composition

```elixir
# Implement an adapter with multiple traits
defmodule MyAdapter do
  use PrismaticStorageCore.Adapter,
    traits: [Storable, Queryable, Streamable]

  # Compile-time verification ensures all required callbacks are implemented
end
```

### Contract Testing

```elixir
# Using the contract test suite in adapter tests
defmodule PrismaticStorageEts.AdapterTest do
  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageEts.Adapter,
    traits: [Storable, Queryable, Streamable]
end
```

## Testing

Contract testing is the primary testing mechanism for Storage Core. The shared contract test suite verifies that every adapter correctly implements the required protocols and behaviors.

```bash
mix test apps/prismatic_storage_core/test
mix test apps/prismatic_storage_core/test --cover
```

| Test Category | Tests | What It Verifies |
|--------------|-------|------------------|
| CRUD Operations | 24 | get/put/delete/update correctness, error handling |
| Query Operations | 18 | Filter, sort, paginate, aggregate accuracy |
| Batch Operations | 12 | Bulk insert/delete atomicity and performance |
| Transaction Support | 8 | Commit, rollback, isolation level compliance |
| Concurrency | 10 | Race condition handling, read/write consistency |
| Error Handling | 15 | Missing keys, invalid data, timeout behavior |
| Property-Based | 20+ | Randomized input testing with StreamData/PropCheck |

### Property-Based Test Examples

```elixir
property "round-trip consistency" do
  check all key <- binary(), value <- map_of(atom(), term()) do
    :ok = Adapter.put(:test_table, key, value)
    assert {:ok, ^value} = Adapter.get(:test_table, key)
  end
end
```

## Integration Points

Storage Core integrates with every storage adapter in the platform:

| Adapter | Type | Latency | Best For |
|---------|------|---------|----------|
| **[Prismatic Storage ETS](@/apps/prismatic-storage-ets.md)** | In-memory | Microseconds | Hot caches, session state |
| **[Prismatic Storage Ecto](@/apps/prismatic-storage-ecto.md)** | Relational | Milliseconds | Entities, complex queries |
| **[Prismatic Storage Redis](@/apps/prismatic-storage-redis.md)** | Cache/KV | Sub-millisecond | Rate limiting, pub/sub |
| **[Prismatic Storage KuzuDB](@/apps/prismatic-storage-kuzudb.md)** | Graph | Milliseconds | Entity relationships |
| **[Prismatic Storage Meilisearch](@/apps/prismatic-storage-meilisearch.md)** | Search | Milliseconds | Full-text search |
| **[Prismatic Storage DuckDB](@/apps/prismatic-storage-duckdb.md)** | Analytical | Varies | Aggregations, reporting |

## NABLA Compliance

Storage Core enforces epistemic provenance at the data layer. Every storage operation emits telemetry events with timestamps, adapter identifiers, and operation metadata, satisfying the Provenance Mandatory axiom. The multi-adapter architecture inherently supports Signal Plurality -- data can be stored and queried across multiple independent backends, preventing single-source dependency. Contract testing provides formal verification that adapter implementations maintain data integrity invariants, aligning with the Trinity Gate's structural consistency requirement. The trait system's capability checking ensures that operations are only attempted on adapters that support them, preventing silent data loss from unsupported operations.

## Performance

| Metric | Value |
|--------|-------|
| Protocol dispatch overhead | Zero (compile-time resolution) |
| Trait capability check | O(1) runtime |
| Contract test suite execution | < 30 seconds per adapter |
| Memory footprint | Minimal (~100KB base) |
| Concurrent adapter support | 6 simultaneous backends |

## Related Resources

- [Prismatic Storage](@/apps/prismatic-storage.md) -- Unified storage facade consuming Core contracts
- [Prismatic](@/apps/prismatic.md) -- Core application consuming storage services through the adapter protocol
- [Prismatic Testing](@/apps/prismatic-testing.md) -- Contract test infrastructure shared across all adapters
