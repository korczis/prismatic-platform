+++
title = "ETS"
weight = 31
[extra]
category = "database"
description = "Erlang Term Storage - high-performance in-memory storage built into the BEAM virtual machine"
url = "https://www.erlang.org/doc/man/ets.html"
version = "Built-in"
icon = "ets"
color = "red"
+++

## Overview

ETS (Erlang Term Storage) is the high-performance in-memory data store built directly into the [BEAM](@/glossary/beam.md) virtual machine. The Prismatic Platform uses ETS extensively for caching, registries, real-time state management, and high-throughput data that does not require disk persistence. ETS tables provide O(1) lookups and can handle millions of reads per second without any external dependencies.

The platform uses ETS for its [agent registry](@/glossary/agent-registry.md) (tracking 404+ agent states), API endpoint discovery cache, session data, rate limiter state, and real-time [metrics](@/glossary/metrics.md) aggregation. ETS's ability to be shared across processes (unlike process state) makes it ideal for data that needs to be accessed by multiple agents or request handlers simultaneously.

ETS supports multiple table types -- set, ordered_set, bag, and duplicate_bag -- each optimized for different access patterns. The platform leverages ordered_sets for priority queues and time-ordered data, sets for key-value caches, and bags for multi-value indexes.

## Key Features

- **O(1) Lookups**: Constant-time key-based access for set and bag types
- **Concurrent Access**: Built-in read/write concurrency options
- **Table Types**: Set, ordered_set, bag, and duplicate_bag
- **Match Specifications**: Compiled [pattern matching](@/glossary/pattern-matching.md) for efficient queries
- **No Serialization**: Native Erlang term storage without encoding overhead
- **Memory Management**: Configurable memory limits with heir mechanisms

## Platform Integration

ETS powers caching, registries, and high-speed state management.

```elixir
defmodule PrismaticApi.EndpointRegistry do
  @table :api_endpoint_registry

  def init do
    :ets.new(@table, [:named_table, :set, :public, read_concurrency: true])
  end

  def register(app, action, module, function, arity) do
    :ets.insert(@table, {{app, action}, module, function, arity})
  end

  def lookup(app, action) do
    case :ets.lookup(@table, {app, action}) do
      [{_key, module, function, arity}] -> {:ok, {module, function, arity}}
      [] -> {:error, :not_found}
    end
  end

  def all_endpoints do
    :ets.tab2list(@table)
  end
end
```

## Configuration

```elixir
# ETS table creation with tuned options
:ets.new(:prismatic_cache, [
  :named_table,
  :public,
  :set,
  read_concurrency: true,
  write_concurrency: true,
  decentralized_counters: true
])
```

## Related Technologies

- [BEAM VM](@/technologies/beam.md) - The runtime providing ETS
- [Redis](@/technologies/redis.md) - External caching alternative
- [Erlang/OTP](@/technologies/erlang-otp.md) - The platform providing ETS

## Related Apps

- [prismatic_storage_ets](@/apps/prismatic-storage-ets.md) - ETS adapter
- [prismatic_api](@/apps/prismatic-api.md) - Endpoint registry cache
- [prismatic_agents](@/apps/prismatic-agents.md) - Agent state registry
