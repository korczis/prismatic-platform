+++
title = "Prismatic Storage"
weight = 5
[extra]
icon = "database"
color = "green"
description = "Unified storage layer with 7 adapters and trait-based protocols"
category = "Storage"
files = "1240"
status = "Production"
port = "N/A"
+++

## Overview

Prismatic Storage provides a unified storage abstraction layer supporting 7 different storage backends through a trait-based protocol system. Enables seamless data operations across diverse storage technologies.

## Storage Adapters

### Core Adapters
- **ETS**: In-memory storage for high-speed operations
- **Ecto**: PostgreSQL/database persistence
- **Redis**: Distributed caching and pub/sub
- **Meilisearch**: Full-text search and indexing
- **KuzuDB**: Graph database for relationship queries
- **DuckDB**: Analytical queries and columnar storage

### Specialized Storage
- **Memory**: Pure in-memory structures
- **File**: Direct filesystem operations

## Architecture

```
Storage.Trait → Protocol Definition → Adapter Implementation → Backend
```

### Trait System
```elixir
defprotocol PrismaticStorage.Trait.Readable do
  @spec read(adapter, key) :: {:ok, value} | {:error, reason}
  def read(adapter, key)
end

defprotocol PrismaticStorage.Trait.Writable do
  @spec write(adapter, key, value) :: :ok | {:error, reason}
  def write(adapter, key, value)
end
```

## Key Features

### Unified Interface
- Single API across all storage types
- Adapter-agnostic application code
- Runtime adapter switching
- Configuration-driven selection

### Protocol Compliance
- **Readable**: Get operations
- **Writable**: Put operations
- **Queryable**: Search and filter
- **Indexable**: Full-text and semantic search
- **Graphable**: Relationship queries
- **Cacheable**: Performance optimization

### Performance Optimization
- Adapter-specific optimizations
- Query routing based on data type
- Automatic caching layers
- Connection pooling

## Usage Examples

```elixir
# Generic storage operations
{:ok, value} = PrismaticStorage.read(:ets_adapter, "key")
:ok = PrismaticStorage.write(:redis_adapter, "key", value)

# Adapter-specific features
{:ok, results} = PrismaticStorage.search(:meilisearch_adapter, query)
{:ok, path} = PrismaticStorage.traverse(:kuzu_adapter, start_node, relationship)

# Multi-adapter operations
PrismaticStorage.replicate(source_adapter, target_adapter, dataset)
```

## Configuration

### Adapter Selection
```elixir
config :prismatic_storage,
  default_adapter: :ets_adapter,
  cache_adapter: :redis_adapter,
  search_adapter: :meilisearch_adapter,
  graph_adapter: :kuzu_adapter
```

### Connection Management
- Pool sizes per adapter
- Connection timeouts
- Retry strategies
- Health monitoring

## Contract Testing

### Adapter Validation
```elixir
use PrismaticStorage.AdapterContractTest,
  adapter_module: MyCustomAdapter
```

### Test Coverage
- 121 comprehensive tests
- Contract compliance verification
- Performance benchmarking
- Error handling validation

## Production Status

**Status**: Production Core
**Adapters**: 7 active, 2 experimental
**Test Coverage**: 100% contract compliance
**Performance**: Sub-millisecond operations (ETS/Redis)