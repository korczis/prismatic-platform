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

Prismatic Storage ETS implements the platform's storage adapter protocol using Erlang Term Storage (ETS). It provides microsecond-latency data access for hot data, caches, session state, and high-throughput workloads. ETS tables are managed with automatic lifecycle, memory monitoring, and optional disk persistence.

## Key Features

### Performance
- Microsecond read/write latency
- Concurrent read access with write serialization
- Memory-efficient storage with compressed tables
- No serialization overhead for Erlang terms

### Management
- Automatic table lifecycle with supervision
- Memory usage monitoring and alerting
- Configurable table types (set, ordered_set, bag)
- Automatic cleanup with TTL support

### Persistence
- Optional disk backup on graceful shutdown
- Periodic snapshot to disk
- Recovery from disk on startup
- DETS fallback for durability

## Usage

```elixir
# Store via adapter protocol
PrismaticStorageEts.put(:cache, "key", value, ttl: :timer.minutes(5))

# Retrieve
{:ok, value} = PrismaticStorageEts.get(:cache, "key")

# Pattern matching queries
{:ok, results} = PrismaticStorageEts.match(:entities, %{type: :domain})
```
