+++
title = "Cache Eviction"
weight = 50
[extra]
description = "The process of removing entries from a cache to free memory or maintain data freshness, using strategies like TTL, LRU, LFU, or size-based eviction"
category = "architecture"
related_terms = ["cache", "configuration", "consistency", "benchmark", "batch-processing"]
tags = ["glossary", "cache-eviction", "caching", "ttl", "lru", "memory-management", "ets", "beam"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "8 min"
difficulty = "intermediate"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Cache eviction policies prevent unbounded memory growth while maintaining data freshness, critical for the Prismatic Platform's ETS-backed registries and OSINT data caches"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["cache eviction", "TTL", "LRU", "LFU", "eviction policy", "memory management", "cache invalidation", "expiration", "cache size", "data freshness"]
image = "/images/sections/glossary.png"
image_alt = "Cache Eviction - Prismatic Platform"
word_count = 850
see_also = ["capabilities", "architecture", "agents"]
+++

## Definition

Cache eviction is the process of selecting and removing entries from a cache to reclaim memory, maintain data freshness, or enforce size constraints. Since caches have finite capacity, an eviction policy determines which entries to remove when the cache reaches its limits or when cached data becomes stale. The choice of eviction policy directly impacts cache hit rates, memory usage, and data consistency.

In the Prismatic Platform, cache eviction operates on ETS tables through TTL-based cleanup (periodic sweeps of expired entries), event-driven invalidation (PubSub notifications on data changes), and size-based limits for bounded caches.

## Technical Deep Dive

### Eviction Policies

| Policy | Selection Criteria | Hit Rate | Complexity | Prismatic Usage |
|--------|-------------------|----------|------------|-----------------|
| **TTL** | Time since insertion | Good | O(1) insert, O(n) sweep | OSINT feed cache |
| **LRU** | Least Recently Used | Excellent | O(1) with doubly-linked list | API response cache |
| **LFU** | Least Frequently Used | Very Good | O(log n) | Not used |
| **FIFO** | First In, First Out | Fair | O(1) | Telemetry buffer |
| **Size-based** | Cache exceeds max size | Varies | O(1) check | ETS table limits |
| **Event-based** | External trigger | Perfect freshness | O(1) per event | PubSub invalidation |

## Architecture and Implementation

```elixir
defmodule PrismaticCache.EvictionManager do
  @moduledoc """
  Manages cache eviction across multiple ETS-backed caches.
  Supports TTL, size-based, and event-driven eviction strategies.
  """

  use GenServer

  @type eviction_config :: %{
          table: atom(),
          strategy: :ttl | :size | :event,
          max_size: non_neg_integer() | :unlimited,
          ttl_ms: non_neg_integer() | nil,
          check_interval_ms: non_neg_integer()
        }

  @spec evict_expired(atom()) :: non_neg_integer()
  def evict_expired(table) do
    now = System.monotonic_time(:millisecond)
    expired = :ets.select(table, [{{:"$1", :_, :"$2"}, [{:<, :"$2", now}], [:"$1"]}])
    Enum.each(expired, &:ets.delete(table, &1))

    count = length(expired)
    if count > 0 do
      :telemetry.execute([:prismatic, :cache, :evicted], %{count: count}, %{table: table})
    end
    count
  end

  @spec evict_by_size(atom(), non_neg_integer()) :: non_neg_integer()
  def evict_by_size(table, max_size) do
    current_size = :ets.info(table, :size)

    if current_size > max_size do
      to_remove = current_size - max_size
      keys = :ets.select(table, [{{:"$1", :_, :_}, [], [:"$1"]}], to_remove)
      |> elem(0)

      Enum.each(keys, &:ets.delete(table, &1))
      length(keys)
    else
      0
    end
  end
end
```

## Usage in Prismatic Platform

- **OSINT Feed Cache**: TTL-based eviction (15-minute default) for external API responses
- **ASN Lookup Cache**: 24-72 hour TTL for network intelligence data
- **API Response Cache**: Size-based eviction to bound memory usage
- **Session Cache**: TTL eviction aligned with session timeout configuration
- **Quality DNA**: Event-based invalidation when quality scores change
- **Telemetry Buffer**: FIFO eviction for bounded telemetry event buffers

## Best Practices

1. **Match policy to access patterns**: LRU for request caches, TTL for time-sensitive data, event-based for consistency-critical data.
2. **Monitor eviction rates**: High eviction rates indicate the cache is too small or TTL is too short.
3. **Use lazy eviction with periodic sweeps**: Check TTL on read (lazy) plus periodic background sweep for cleanup.
4. **Set reasonable size limits**: Unbounded caches will eventually consume all available memory.
5. **Log eviction events**: Emit telemetry events on eviction for cache tuning and capacity planning.

## Related Terms

- [Cache](@/glossary/cache.md) -- the storage layer being managed
- **Configuration** -- eviction policy configuration
- **Consistency** -- freshness guarantees affected by eviction timing
- [Benchmark](@/glossary/benchmark.md) -- measuring eviction impact on performance

## See Also

- [ETS Documentation](https://www.erlang.org/doc/man/ets.html) -- storage foundation for caches
- [Cache Design Patterns](https://docs.aws.amazon.com/whitepapers/latest/database-caching-strategies-using-redis/caching-patterns.html) -- industry caching patterns

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
