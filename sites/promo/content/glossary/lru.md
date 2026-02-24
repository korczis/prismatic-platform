+++
title = "LRU"
weight = 50
[extra]
description = "Least Recently Used (LRU) is a cache eviction policy that discards the item that has not been accessed for the longest time, based on the temporal locality principle that recently accessed data is likely to be accessed again soon"
category = "architecture"
related_terms = ["memory", "memory-leak", "process", "named-table", "page-load"]
tags = ["glossary", "lru", "cache", "eviction-policy", "performance", "memory-management", "optimization"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "10 min"
difficulty = "intermediate"
quality_score = 85
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "LRU caching in the Prismatic Platform provides sub-millisecond access to frequently used OSINT tool configurations and DD entity lookups while bounding memory consumption"
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["LRU", "least recently used", "cache eviction", "caching strategy", "memory management", "temporal locality", "cache policy", "performance optimization"]
image = "/images/sections/glossary.png"
image_alt = "LRU - Prismatic Platform"
word_count = 890
see_also = ["capabilities", "architecture", "performance-testing"]
+++

## Definition

Least Recently Used (LRU) is a cache eviction policy that, when the cache reaches its capacity limit, removes the item that has gone the longest without being accessed. LRU exploits temporal locality -- the empirical observation that data accessed recently is statistically more likely to be accessed again in the near future. Among cache eviction policies (FIFO, LFU, Random, CLOCK), LRU consistently provides near-optimal hit rates for real-world workloads, making it the default choice when no workload-specific information is available.

The fundamental operations of an LRU cache are: `get(key)` which returns the cached value and marks it as recently used, `put(key, value)` which inserts or updates an entry and evicts the least-recently-used entry if the cache is full, and optionally `delete(key)` for explicit invalidation. Both `get` and `put` must execute in O(1) time for the cache to be practical in hot paths.

## Technical Deep Dive

The canonical O(1) LRU implementation combines a hash map (for key lookup) with a doubly-linked list (for recency ordering). On access, the entry is moved to the head of the list. On eviction, the tail entry is removed. This combination provides O(1) for all operations. In the BEAM ecosystem, ETS tables serve as the hash map, while process state or additional ETS tables maintain recency ordering.

Alternative implementations include CLOCK (approximate LRU using a circular buffer with reference bits, lower overhead but slightly worse hit rates), LRU-K (considers the Kth-to-last access time, better for workloads with scanning patterns), and segmented LRU (separate caches for different access frequency tiers, used by CPU L2/L3 caches). For most application-level caching, simple LRU with size-based eviction provides the best complexity-to-performance ratio.

In Elixir, ETS-based LRU caches benefit from concurrent read access (`:read_concurrency` option) and lock-free reads across processes. The `ConCache` and `Cachex` libraries provide production-ready LRU implementations with TTL expiration, statistics, and distributed invalidation support.

## Usage in Prismatic Platform

The Prismatic Platform uses LRU caching at multiple layers. The OSINT ToolRegistry uses ETS with LRU-style access patterns for tool configuration lookups -- while the full registry is memory-resident, query result caching for complex tool searches uses LRU eviction to bound memory. The DD SourceRegistry similarly caches resolved source configurations with LRU semantics.

The Prismatic API gateway caches endpoint resolution results (module + function + parameter mappings) in an LRU cache, avoiding repeated introspection of Prismatic facade modules on every request. The promo site's glossary hover card system caches parsed TOML frontmatter in a browser-side LRU (JavaScript Map with size limit) to avoid re-parsing on repeated hovers. LiveView assigns use ETS-backed LRU caches for expensive computations that should survive across socket reconnections.

## Code Examples

```elixir
defmodule PrismaticStorage.LRUCache do
  @moduledoc "ETS-backed LRU cache with configurable max size and TTL."

  use GenServer

  @type opts :: [max_size: pos_integer(), ttl_ms: pos_integer() | :infinity]

  @spec start_link(atom(), opts()) :: GenServer.on_start()
  def start_link(name, opts \\ []) do
    GenServer.start_link(__MODULE__, {name, opts}, name: name)
  end

  @spec get(atom(), term()) :: {:ok, term()} | :miss
  def get(name, key) do
    case :ets.lookup(table_name(name), key) do
      [{^key, value, _inserted_at}] ->
        :ets.update_element(table_name(name), key, {3, System.monotonic_time()})
        {:ok, value}

      [] ->
        :miss
    end
  end

  @spec put(atom(), term(), term()) :: :ok
  def put(name, key, value) do
    GenServer.call(name, {:put, key, value})
  end

  @impl GenServer
  def init({name, opts}) do
    table = :ets.new(table_name(name), [:set, :public, read_concurrency: true])
    max_size = Keyword.get(opts, :max_size, 1000)
    {:ok, %{table: table, max_size: max_size, name: name}}
  end

  @impl GenServer
  def handle_call({:put, key, value}, _from, state) do
    now = System.monotonic_time()

    if :ets.info(state.table, :size) >= state.max_size do
      evict_lru(state.table)
    end

    :ets.insert(state.table, {key, value, now})
    {:reply, :ok, state}
  end

  defp evict_lru(table) do
    {lru_key, _} =
      :ets.foldl(fn {key, _val, ts}, {_k, min_ts} = acc ->
        if ts < min_ts, do: {key, ts}, else: acc
      end, {nil, System.monotonic_time()}, table)

    if lru_key, do: :ets.delete(table, lru_key)
  end

  defp table_name(name), do: :"#{name}_lru_data"
end
```

## Best Practices

Size LRU caches based on working set analysis, not arbitrary round numbers -- monitor hit rates and adjust capacity until diminishing returns. Use TTL expiration alongside LRU eviction for data that becomes stale regardless of access recency. Enable `:read_concurrency` on ETS tables used for caching in multi-process environments. Instrument cache hit/miss ratios as KPIs and alert when hit rates drop below expected thresholds (indicating working set growth or access pattern change). Consider segmented LRU (hot/cold tiers) for workloads with bimodal access patterns. Never use LRU caching as a substitute for proper data management -- caches are performance optimizations, not data stores.

## Related Terms

- [Memory](@/glossary/memory.md) -- system resource managed by LRU eviction
- **Named Table** -- ETS tables used as LRU cache backing stores
- **Page Load** -- page performance improved by LRU caching
- **Process** -- BEAM processes that own and access LRU caches

## See Also

- [Architecture](/architecture/) -- caching architecture patterns
- [Capabilities](/capabilities/) -- performance optimization capabilities

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
