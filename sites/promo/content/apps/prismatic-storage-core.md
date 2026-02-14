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

[Prismatic Storage](@/glossary/prismatic-storage.md) Core defines the storage abstraction layer used by all storage adapters. It provides [protocol](@/glossary/protocol.md) definitions, [behavior](@/glossary/behaviour.md) contracts, and shared traits that ensure every storage backend ([ETS](@/glossary/ets.md), [Ecto](@/glossary/ecto.md), [Redis](@/glossary/redis.md), [KuzuDB](@/glossary/kuzudb.md), [Meilisearch](@/glossary/meilisearch.md), [DuckDB](@/glossary/duckdb.md)) presents a consistent interface to application code.

This application is the cornerstone of the platform's storage strategy: application code never interacts with a specific storage backend directly. Instead, it programs against the protocols and behaviors defined in Storage Core. This indirection enables backend-agnostic data access, multi-adapter query federation, runtime adapter switching, and comprehensive contract testing -- all without modifying a single line of application code.

## Trait/Protocol/Behaviour Design

The storage abstraction layer uses three complementary [Elixir](@/glossary/elixir.md) mechanisms to define the contract between application code and storage backends:

### Design Pattern Hierarchy

| Mechanism | Purpose | Enforcement | Example |
|-----------|---------|-------------|---------|
| **[Protocol](@/glossary/protocol.md)** | Polymorphic dispatch based on data type | Compile-time (protocol consolidation) | `Storable` protocol for entity serialization |
| **[Behaviour](@/glossary/behaviour.md)** | Required callback contract for adapters | Compile-time (`@callback` + Dialyzer) | `StorageAdapter` behaviour for CRUD operations |
| **Trait** | Composable capability modules via `use` | Runtime (capability checking) | `Queryable` trait for filter/sort/paginate |

### Protocol Definitions

```elixir
# Storable protocol - every entity must implement
defprotocol PrismaticStorageCore.Storable do
  @doc "Convert entity to storage-native format"
  @spec to_storage(t()) :: {:ok, map()} | {:error, term()}
  def to_storage(entity)

  @doc "Reconstruct entity from storage format"
  @spec from_storage(t(), map()) :: {:ok, t()} | {:error, term()}
  def from_storage(entity, data)

  @doc "Return storage key for entity"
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

Traits enable adapters to declare optional capabilities beyond the base contract:

| Trait | Capability | Adapters Supporting |
|-------|-----------|-------------------|
| **`Queryable`** | Filter, sort, paginate, aggregate | Ecto, KuzuDB, Meilisearch, DuckDB |
| **`Transactional`** | ACID transactions | Ecto, KuzuDB |
| **`Batchable`** | Bulk insert/delete operations | All adapters |
| **`Searchable`** | Full-text search with ranking | Meilisearch, Ecto (tsvector) |
| **`GraphTraversable`** | Graph traversal queries | KuzuDB |
| **`Cacheable`** | TTL-based caching | ETS, Redis |
| **`Subscribable`** | Change notifications | ETS (via PubSub), Redis (pub/sub) |

## Adapter Contract Testing

Every storage adapter must pass a comprehensive contract test suite that verifies behavioral compliance:

```elixir
# Using the contract test suite in adapter tests
defmodule PrismaticStorageEts.AdapterTest do
  use PrismaticStorageCore.AdapterContractTest,
    adapter_module: PrismaticStorageEts.Adapter,
    setup_fn: &PrismaticStorageEts.TestHelper.setup/1,
    teardown_fn: &PrismaticStorageEts.TestHelper.teardown/1
end
```

### Contract Test Coverage

| Test Category | Tests | What It Verifies |
|--------------|-------|-----------------|
| **CRUD Operations** | 24 | get/put/delete/update correctness, error handling |
| **Query Operations** | 18 | Filter, sort, paginate, aggregate accuracy |
| **Batch Operations** | 12 | Bulk insert/delete atomicity and performance |
| **Transaction Support** | 8 | Commit, rollback, isolation level compliance |
| **Concurrency** | 10 | Race condition handling, read/write consistency |
| **Error Handling** | 15 | Missing keys, invalid data, timeout behavior |
| **[Property-Based](@/glossary/property-based-testing.md)** | 20+ | Randomized input testing for edge cases |

### Contract Test Properties

```elixir
# Property: get after put returns the same value
property "round-trip consistency" do
  check all key <- binary(), value <- map_of(atom(), term()) do
    :ok = Adapter.put(:test_table, key, value)
    assert {:ok, ^value} = Adapter.get(:test_table, key)
  end
end

# Property: delete after put returns :error on get
property "delete removes entry" do
  check all key <- binary(), value <- map_of(atom(), term()) do
    :ok = Adapter.put(:test_table, key, value)
    :ok = Adapter.delete(:test_table, key)
    assert {:error, :not_found} = Adapter.get(:test_table, key)
  end
end
```

## Multi-Backend Support

### Supported Adapters

| Adapter | Type | Latency | Durability | Best For |
|---------|------|---------|------------|----------|
| **[ETS](@/glossary/ets.md)** | In-memory | Microseconds | Volatile | Hot caches, session state, real-time counters |
| **[Ecto](@/glossary/ecto.md) ([PostgreSQL](@/glossary/postgresql.md))** | Relational | Milliseconds | Durable | Entities, relationships, complex queries |
| **[Redis](@/glossary/redis.md)** | Cache/KV | Sub-millisecond | Configurable | Rate limiting, distributed locks, pub/sub |
| **[KuzuDB](@/glossary/kuzudb.md)** | Graph | Milliseconds | Durable | Entity relationships, traversal queries |
| **[Meilisearch](@/glossary/meilisearch.md)** | Search | Milliseconds | Durable | Full-text search, typo-tolerant queries |
| **[DuckDB](@/glossary/duckdb.md)** | Analytical | Varies | Durable | Aggregations, time-series analysis, reporting |

### Storage Routing

The storage router selects the optimal backend based on operation type and data characteristics:

```elixir
# Adapter-agnostic storage through unified interface
PrismaticStorage.put(:entities, entity)
{:ok, entity} = PrismaticStorage.get(:entities, id)

# Explicit adapter selection when needed
{:ok, results} = PrismaticStorage.query(:entities,
  where: [type: :domain],
  adapter: :ecto)

# Multi-adapter query federation
{:ok, results} = PrismaticStorage.federated_query(:entities, %{
  ecto: [where: [status: :active]],
  meilisearch: [search: "example.com"],
  kuzudb: [traverse: {:connected_to, depth: 3}]
})
```

### Routing Rules

| Data Pattern | Primary Adapter | Fallback | Rationale |
|-------------|----------------|----------|-----------|
| **Hot read** (< 1ms required) | ETS | Redis | Lowest latency for frequent access |
| **Persistent entity** | Ecto (PostgreSQL) | DuckDB | ACID guarantees, complex queries |
| **Relationship query** | KuzuDB | Ecto (joins) | Native graph traversal |
| **Full-text search** | Meilisearch | Ecto (tsvector) | Typo tolerance, relevance ranking |
| **Time-series** | DuckDB | Ecto (TimescaleDB) | Columnar storage for aggregation |
| **Distributed cache** | Redis | ETS | Cross-node availability |

### Read/Write Split

```elixir
# Write to durable storage, cache in ETS
PrismaticStorage.put(:entities, entity, write_through: [:ecto, :ets])

# Read from cache first, fall back to durable
PrismaticStorage.get(:entities, id, read_preference: [:ets, :ecto])
```

## Automatic Failover

When an adapter becomes unavailable, the storage layer automatically routes to a fallback:

| Primary | Failover To | Detection | Recovery |
|---------|------------|-----------|----------|
| Redis | ETS | [Circuit breaker](@/glossary/circuit-breaker.md) (3 failures) | Health check every 30s |
| KuzuDB | Ecto (SQL joins) | Connection timeout | Reconnection with backoff |
| Meilisearch | Ecto (tsvector) | HTTP error | Service health endpoint |
| DuckDB | Ecto (aggregations) | Process crash | [Supervisor](@/glossary/supervisor.md) restart |

## Integration Points

| Integrates With | Purpose |
|----------------|---------|
| **[Prismatic Storage ETS](@/apps/prismatic-storage-ets.md)** | In-memory adapter implementation |
| **[Prismatic Storage Ecto](@/apps/prismatic-storage-ecto.md)** | PostgreSQL adapter implementation |
| **[Prismatic Storage Redis](@/apps/prismatic-storage-redis.md)** | Redis adapter implementation |
| **[Prismatic Storage KuzuDB](@/apps/prismatic-storage-kuzudb.md)** | Graph database adapter implementation |
| **[Prismatic Storage Meilisearch](@/apps/prismatic-storage-meilisearch.md)** | Search engine adapter implementation |
| **[Prismatic Storage DuckDB](@/apps/prismatic-storage-duckdb.md)** | Analytical database adapter implementation |
| **[Prismatic](@/apps/prismatic.md)** | Core application consuming storage services |

## Related Components

- [Prismatic Storage](@/apps/prismatic-storage.md) - Unified storage facade
- [Prismatic Storage ETS](@/apps/prismatic-storage-ets.md) - In-memory adapter
- [Prismatic Storage Ecto](@/apps/prismatic-storage-ecto.md) - PostgreSQL adapter
- [Prismatic Storage KuzuDB](@/apps/prismatic-storage-kuzudb.md) - Graph adapter

## Related Agents

- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Ensures all storage adapters correctly implement the Core protocol contract
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews storage abstraction design and multi-backend routing strategies
- [Elixir Architect](@/agents/elixir-architect.md) -- Validates protocol, behaviour, and trait design patterns follow Elixir conventions

## Related Capabilities

- [Cross-Domain Flexibility](@/capabilities/cross-domain-flexibility.md) -- Unified storage interface enabling backend-agnostic data access across all domains
- [Quality Gates](@/capabilities/quality-gates.md) -- Comprehensive contract test suite verifying adapter compliance across all backends
- [AIAD Standard](@/capabilities/aiad-standard.md) -- Storage adapter design follows platform-wide AIAD component standards
