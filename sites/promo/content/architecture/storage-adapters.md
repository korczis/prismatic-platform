+++
title = "Storage Adapters"
weight = 6
[extra]
icon = "database"
color = "emerald"
description = "Unified storage abstraction across PostgreSQL, ETS, Redis, and KuzuDB"
+++

## Overview

Prismatic Platform abstracts storage behind a unified protocol, enabling seamless switching between backends without changing business logic. Each adapter optimizes for its storage engine's strengths.

## Adapter Architecture

```
Business Logic
      ↓
PrismaticStorage.Protocol
      ↓
┌─────────────────────────────────────────┐
│                Adapters                  │
├──────────┬──────────┬─────────┬─────────┤
│   ETS    │   Ecto   │  Redis  │  Kuzu   │
│ In-memory│PostgreSQL│ Cache   │ Graph   │
└──────────┴──────────┴─────────┴─────────┘
```

## Storage Protocol

All adapters implement the same interface:

```elixir
defprotocol PrismaticStorage.Protocol do
  @spec get(t(), key :: term()) :: {:ok, value :: term()} | {:error, :not_found}
  def get(adapter, key)

  @spec put(t(), key :: term(), value :: term()) :: :ok | {:error, term()}
  def put(adapter, key, value)

  @spec delete(t(), key :: term()) :: :ok | {:error, term()}
  def delete(adapter, key)

  @spec list(t(), opts :: keyword()) :: {:ok, [term()]} | {:error, term()}
  def list(adapter, opts)
end
```

## Adapters

### ETS Adapter

Ultra-fast in-memory storage:

| Use Case | Latency |
|----------|---------|
| Agent state | < 1μs |
| Session data | < 1μs |
| Configuration | < 1μs |
| Rate limiting | < 1μs |

```elixir
defmodule PrismaticStorageEts.Adapter do
  defstruct [:table, :name]

  def new(name, opts \\ []) do
    table = :ets.new(name, [:set, :public | opts])
    %__MODULE__{table: table, name: name}
  end
end

defimpl PrismaticStorage.Protocol, for: PrismaticStorageEts.Adapter do
  def get(%{table: table}, key) do
    case :ets.lookup(table, key) do
      [{^key, value}] -> {:ok, value}
      [] -> {:error, :not_found}
    end
  end
end
```

### Ecto Adapter

PostgreSQL with full ACID guarantees:

| Use Case | Features |
|----------|----------|
| Assets | JSONB, indexes, full-text |
| Events | Append-only, partitioning |
| Users | Encryption, constraints |
| Audit | Immutable, triggers |

```elixir
defmodule PrismaticStorageEcto.Adapter do
  defstruct [:repo, :schema]

  def new(repo, schema) do
    %__MODULE__{repo: repo, schema: schema}
  end
end

defimpl PrismaticStorage.Protocol, for: PrismaticStorageEcto.Adapter do
  def get(%{repo: repo, schema: schema}, key) do
    case repo.get(schema, key) do
      nil -> {:error, :not_found}
      record -> {:ok, record}
    end
  end
end
```

### KuzuDB Adapter

Graph relationships and traversals:

| Use Case | Capability |
|----------|------------|
| Agent relationships | Multi-hop queries |
| Dependency graphs | Cycle detection |
| Attack paths | Shortest path |
| Knowledge graphs | Pattern matching |

```elixir
defmodule PrismaticStorageKuzu.Adapter do
  defstruct [:database, :connection]

  def query(adapter, cypher) do
    Kuzu.execute(adapter.connection, cypher)
  end
end
```

### Redis Adapter

Distributed caching and pub/sub:

| Use Case | Feature |
|----------|---------|
| Session cache | TTL support |
| Rate limiting | Atomic counters |
| Pub/Sub | Real-time events |
| Distributed locks | Redlock |

## Multi-Adapter Patterns

### Read-Through Cache

```elixir
defmodule PrismaticStorage.CachedAdapter do
  def get(key) do
    case PrismaticStorageEts.get(key) do
      {:ok, value} ->
        {:ok, value}
      {:error, :not_found} ->
        case PrismaticStorageEcto.get(key) do
          {:ok, value} ->
            PrismaticStorageEts.put(key, value)
            {:ok, value}
          error ->
            error
        end
    end
  end
end
```

### Write-Behind Pattern

```elixir
defmodule PrismaticStorage.WriteBehind do
  def put(key, value) do
    # Immediate write to cache
    :ok = PrismaticStorageEts.put(key, value)

    # Async write to persistent storage
    Task.start(fn ->
      PrismaticStorageEcto.put(key, value)
    end)

    :ok
  end
end
```

## Performance Comparison

| Adapter | Read | Write | Use Case |
|---------|------|-------|----------|
| ETS | < 1μs | < 1μs | Hot data, state |
| PostgreSQL | ~1ms | ~5ms | Persistence, queries |
| Redis | ~0.5ms | ~0.5ms | Distributed cache |
| KuzuDB | ~2ms | ~5ms | Graph traversals |
