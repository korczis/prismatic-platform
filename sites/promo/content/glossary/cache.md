+++
title = "Cache"
weight = 50
[extra]
description = "A high-speed data storage layer that stores frequently accessed data closer to the consumer, reducing latency and load on primary data sources"
category = "architecture"
related_terms = ["cache-eviction", "connection-pool", "batch-processing", "configuration", "consistency", "benchmark"]
tags = ["glossary", "cache", "ets", "caching", "performance", "memoization", "genserver", "otp", "beam"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "10 min"
difficulty = "intermediate"
quality_score = 87
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "ETS-backed caching is the Prismatic Platform's primary strategy for sub-millisecond data access, powering the OSINT ToolRegistry, Academy TopicRegistry, and DD SourceRegistry"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["cache", "caching", "ETS cache", "in-memory cache", "cache strategy", "memoization", "TTL", "cache invalidation", "read-through cache", "write-through cache"]
image = "/images/sections/glossary.png"
image_alt = "Cache - Prismatic Platform"
word_count = 1020
see_also = ["capabilities", "architecture", "agents"]
+++

## Definition

A cache is a high-speed data storage layer positioned between a data consumer and a primary data source, storing copies of frequently or recently accessed data to reduce access latency and load on the underlying storage system. Caches exploit the principle of locality -- data accessed once is likely to be accessed again soon. The fundamental trade-off of caching is between data freshness (how current cached data is) and performance (how fast access is).

In the Prismatic Platform, ETS (Erlang Term Storage) serves as the primary caching mechanism, providing sub-microsecond concurrent reads for the OSINT ToolRegistry (127 tools), Academy TopicRegistry, DD SourceRegistry, API endpoint registry, and Dialyzer PLT.

## Technical Deep Dive

### Cache Strategies

| Strategy | Description | Consistency | Prismatic Usage |
|----------|-------------|-------------|-----------------|
| **Read-through** | Cache loads on miss, serves on hit | Eventual | OSINT tool configs |
| **Write-through** | Write to cache and store simultaneously | Strong | Quality DNA |
| **Write-behind** | Write to cache, async flush to store | Eventual | Telemetry metrics |
| **Cache-aside** | Application manages cache explicitly | Application-managed | API responses |
| **Refresh-ahead** | Proactively refresh before expiry | Near-real-time | OSINT feed data |

### Cache Invalidation Strategies

| Strategy | Trigger | Complexity |
|----------|---------|------------|
| **TTL (Time-to-Live)** | Time-based expiration | Low |
| **Event-based** | PubSub notification | Medium |
| **Version-based** | Data version comparison | Medium |
| **Manual** | Explicit invalidation call | Low |
| **None (immutable)** | Data never changes | Minimal |

## Architecture and Implementation

```elixir
defmodule PrismaticCache.TTLCache do
  @moduledoc """
  ETS-backed cache with TTL expiration for the Prismatic Platform.
  GenServer manages TTL enforcement; reads bypass directly to ETS.
  This pattern provides sub-microsecond reads with serialized writes.
  """

  use GenServer

  @table :ttl_cache
  @default_ttl :timer.minutes(15)
  @cleanup_interval :timer.minutes(1)

  @spec get(term()) :: {:ok, term()} | {:error, :not_found}
  def get(key) do
    case :ets.lookup(@table, key) do
      [{^key, value, expires_at}] ->
        if System.monotonic_time(:millisecond) < expires_at do
          {:ok, value}
        else
          :ets.delete(@table, key)
          {:error, :not_found}
        end
      [] ->
        {:error, :not_found}
    end
  end

  @spec put(term(), term(), non_neg_integer()) :: :ok
  def put(key, value, ttl_ms \\ @default_ttl) do
    GenServer.call(__MODULE__, {:put, key, value, ttl_ms})
  end

  @spec invalidate(term()) :: :ok
  def invalidate(key) do
    :ets.delete(@table, key)
    :ok
  end

  @impl GenServer
  def init(_opts) do
    table = :ets.new(@table, [:set, :named_table, :public, read_concurrency: true])
    schedule_cleanup()
    {:ok, %{table: table}}
  end

  @impl GenServer
  def handle_call({:put, key, value, ttl_ms}, _from, state) do
    expires_at = System.monotonic_time(:millisecond) + ttl_ms
    :ets.insert(@table, {key, value, expires_at})
    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_info(:cleanup, state) do
    now = System.monotonic_time(:millisecond)
    expired = :ets.select(@table, [{{:"$1", :_, :"$2"}, [{:<, :"$2", now}], [:"$1"]}])
    Enum.each(expired, &:ets.delete(@table, &1))

    :telemetry.execute([:prismatic, :cache, :cleanup], %{expired_count: length(expired)}, %{})
    schedule_cleanup()
    {:noreply, state}
  end

  defp schedule_cleanup, do: Process.send_after(self(), :cleanup, @cleanup_interval)
end
```

## Usage in Prismatic Platform

- **OSINT ToolRegistry**: 127 tool configurations cached in ETS with sub-microsecond reads
- **Academy TopicRegistry**: Topic metadata cached in 3 ETS tables (topics, interconnections, search_index)
- **DD SourceRegistry**: Source configurations cached for instant pipeline dispatch
- **API Endpoint Registry**: Auto-discovered endpoints cached in ETS for request routing
- **Dialyzer PLT**: Persistent Lookup Table cached at `priv/plts/dialyzer.plt`
- **ASN Lookups**: Network intelligence cached for 24-72 hours to reduce external API calls
- **Phoenix Sessions**: Session data cached via encrypted cookies

## Best Practices

1. **Use ETS for read-heavy workloads**: ETS concurrent reads bypass GenServer serialization, providing orders-of-magnitude better throughput.
2. **Always have an eviction strategy**: Unbounded caches consume unbounded memory. Implement TTL, LRU, or size-based eviction.
3. **Monitor hit rates**: A cache with low hit rates provides cost without benefit. Track and optimize hit ratios.
4. **Handle cache misses gracefully**: Always implement fallback to the primary data source on cache miss.
5. **Use `read_concurrency: true`**: This ETS option optimizes for concurrent read access at the cost of slightly slower writes.

## Related Terms

- [Cache Eviction](@/glossary/cache-eviction.md) -- strategies for removing cached data
- **Connection Pool** -- pooled connections complementing cache
- **Consistency** -- cache coherence challenges
- [Benchmark](@/glossary/benchmark.md) -- cache performance measurement
- [Batch Processing](@/glossary/batch-processing.md) -- batch cache population

## See Also

- [ETS Documentation](https://www.erlang.org/doc/man/ets.html) -- Erlang Term Storage reference
- [Nebulex](https://hexdocs.pm/nebulex/) -- Elixir distributed caching library
- [Cachex](https://hexdocs.pm/cachex/) -- feature-rich Elixir caching library

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
