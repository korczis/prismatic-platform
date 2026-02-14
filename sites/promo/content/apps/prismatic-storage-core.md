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

[Prismatic Storage](@/glossary/prismatic-storage.md) Core defines the storage abstraction layer used by all storage adapters. It provides [protocol](@/glossary/protocol.md) definitions, behavior contracts, and shared traits that ensure every storage backend ([ETS](@/glossary/ets.md), [Ecto](@/glossary/ecto.md), [Redis](@/glossary/redis.md), [KuzuDB](@/glossary/kuzudb.md), [Meilisearch](@/glossary/meilisearch.md), [DuckDB](@/glossary/duckdb.md)) presents a consistent interface to application code.

## Key Features

### Protocol Definitions
- CRUD operation protocol (get, put, delete, update)
- Query protocol (filter, sort, paginate, aggregate)
- Batch operation protocol (bulk insert, bulk delete)
- Transaction protocol (begin, commit, rollback)

### Adapter Contracts
- Contract test suite for adapter compliance
- Required callback definitions
- Optional capability declarations
- Performance benchmark baselines

### Storage Routing
- Adapter selection based on data type
- Multi-adapter query federation
- Read/write split support
- Automatic failover between adapters

## Supported Adapters

| Adapter | Type | Latency | Durability |
|---------|------|---------|------------|
| ETS | In-memory | Microseconds | Volatile |
| Ecto ([PostgreSQL](@/glossary/postgresql.md)) | Relational | Milliseconds | Durable |
| Redis | Cache/KV | Sub-millisecond | Configurable |
| KuzuDB | Graph | Milliseconds | Durable |
| Meilisearch | Search | Milliseconds | Durable |
| DuckDB | Analytical | Varies | Durable |

## Usage

```elixir
# Adapter-agnostic storage
PrismaticStorage.put(:entities, entity)
{:ok, entity} = PrismaticStorage.get(:entities, id)

# Query across adapters
{:ok, results} = PrismaticStorage.query(:entities,
  where: [type: :domain],
  adapter: :ecto)
```
