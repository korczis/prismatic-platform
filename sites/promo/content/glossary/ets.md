+++
title = "ETS"
weight = 39
[extra]
description = "Erlang Term Storage for high-performance in-memory key-value data"
category = "elixir"
abbreviation = "ETS"
related_terms = ["genserver", "otp", "adapter-pattern", "connection-pooling", "redis", "blackboard", "duckdb", "kuzudb", "meilisearch"]
+++

## Definition & Overview

Erlang Term Storage (ETS) is a built-in in-memory storage system provided by the BEAM virtual machine that offers constant-time key-value operations for native Erlang and Elixir terms. ETS tables are managed by the BEAM runtime and can be accessed concurrently by multiple processes, making them one of the most important building blocks for high-performance data access in OTP applications. Unlike external data stores such as Redis or Memcached, ETS runs entirely within the VM process, eliminating network roundtrip latency, serialization overhead, and external dependency management.

ETS was originally designed as part of the Erlang/OTP platform in the early 1990s and has been battle-tested across telecommunications, financial services, and messaging systems for over three decades. Its design philosophy prioritizes predictable latency and concurrent access, which makes it ideally suited for caching, lookup tables, counters, and any scenario where microsecond-level read performance is required. ETS tables can hold millions of entries while maintaining O(1) or O(log n) access times depending on table type, and they impose no garbage collection overhead on the owning process since they are stored outside the process heap.

## Technical Deep Dive

ETS provides four distinct table types, each optimized for different access patterns:

| Table Type | Behavior | Key Uniqueness | Ordering | Use Case |
|------------|----------|----------------|----------|----------|
| **set** | Hash-based | Unique keys | Unordered | General caching, registries |
| **ordered_set** | Tree-based (AVL) | Unique keys | Key-sorted | Range queries, sorted data |
| **bag** | Hash-based | Duplicate keys, unique tuples | Unordered | Multi-value associations |
| **duplicate_bag** | Hash-based | Fully duplicate allowed | Unordered | Event logs, audit trails |

Access control is configured at table creation through visibility options. **Public** tables allow any process to read and write. **Protected** tables (the default) allow any process to read but only the owner to write. **Private** tables restrict all access to the owning process. Write concurrency can be enabled with `write_concurrency: true` for workloads with many concurrent writers, and read concurrency with `read_concurrency: true` for read-heavy workloads.

ETS match specifications provide a powerful query mechanism that compiles pattern expressions into an internal bytecode format for efficient server-side filtering:

```elixir
# Match specification for finding all entries with value > 100
match_spec = [
  {
    {:"$1", :"$2"},           # Pattern: {key, value}
    [{:>, :"$2", 100}],       # Guard: value > 100
    [{{:"$1", :"$2"}}]        # Result: return {key, value}
  }
]

:ets.select(:my_table, match_spec)
```

Memory management is a critical consideration. ETS tables reside in a separate memory area from process heaps, so they are not subject to per-process garbage collection. However, this also means that data copied into ETS involves a deep copy from the process heap, and data read from ETS is deep-copied back into the reading process. Large binary references (refc binaries) are an exception -- they are reference-counted and shared efficiently.

## Architecture & Implementation

The architectural role of ETS in an OTP application centers on three patterns: caching, shared state, and process-independent storage.

**Caching Pattern**: ETS tables serve as read-through or write-through caches in front of slower storage backends. A GenServer manages cache invalidation and refresh cycles while the ETS table itself handles concurrent read access without bottlenecking on the GenServer's mailbox:

```elixir
defmodule Prismatic.Cache do
  use GenServer

  @table_name :prismatic_cache
  @ttl_seconds 300

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def get(key) do
    case :ets.lookup(@table_name, key) do
      [{^key, value, expires_at}] when expires_at > System.system_time(:second) ->
        {:ok, value}

      _ ->
        :miss
    end
  end

  def put(key, value) do
    expires_at = System.system_time(:second) + @ttl_seconds
    :ets.insert(@table_name, {key, value, expires_at})
    :ok
  end

  @impl true
  def init(_opts) do
    table = :ets.new(@table_name, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    schedule_cleanup()
    {:ok, %{table: table}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    now = System.system_time(:second)

    :ets.select_delete(state.table, [
      {{:_, :_, :"$1"}, [{:<, :"$1", now}], [true]}
    ])

    schedule_cleanup()
    {:noreply, state}
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, :timer.minutes(1))
  end
end
```

**Ownership and Lifecycle**: ETS tables are destroyed when their owning process terminates. For critical tables that must survive process restarts, two strategies are employed: (1) the heir mechanism, which transfers ownership to a designated heir process, and (2) ownership by a dedicated long-lived process (typically a supervisor) rather than the worker that populates the table.

**Table Sizing**: ETS tables grow dynamically and can hold up to approximately 2 billion entries (limited by the BEAM's 32-bit term representation internally). Memory usage scales linearly with the number and size of stored terms.

## Usage in Prismatic Platform

Within the Prismatic Platform, ETS serves as the primary caching and fast-lookup layer across the entire 89-application umbrella architecture. The following table summarizes key ETS usage points:

| Component | Table Purpose | Access Pattern |
|-----------|--------------|----------------|
| **Prismatic API** | Endpoint registry cache | Read-heavy, boot-time populated |
| **StackConversation** | Frame storage with disk persistence | Read-write with periodic flush |
| **AIAD Agent Registry** | O(1) agent lookup across 434 agents | Read-dominant, rarely updated |
| **Quality Floor Guardian** | Quality metric snapshots | Write on scan, read on check |
| **Storage Adapter** | `prismatic_storage_ets` adapter | Full CRUD through adapter protocol |

The `prismatic_storage_ets` adapter implements the platform's storage contract trait, providing a unified interface that abstracts ETS operations behind the same API used for PostgreSQL (Ecto), Meilisearch, KuzuDB, and DuckDB:

```elixir
defmodule PrismaticStorageEts.Adapter do
  @behaviour PrismaticStorageCore.Adapter

  @impl true
  def get(table, key) do
    case :ets.lookup(table, key) do
      [{^key, value}] -> {:ok, value}
      [] -> {:error, :not_found}
    end
  end

  @impl true
  def put(table, key, value) do
    :ets.insert(table, {key, value})
    {:ok, value}
  end

  @impl true
  def delete(table, key) do
    :ets.delete(table, key)
    :ok
  end

  @impl true
  def list(table) do
    entries = :ets.tab2list(table)
    {:ok, entries}
  end
end
```

## Code Examples

### Creating and Using ETS Tables

```elixir
# Named table with optimized concurrency settings
table = :ets.new(:agent_registry, [
  :named_table,
  :set,
  :protected,
  read_concurrency: true
])

# Insert entries
:ets.insert(:agent_registry, {"archer-supreme", %{level: :l3, domain: :tactical}})
:ets.insert(:agent_registry, {"blue-commander", %{level: :l3, domain: :defense}})

# Lookup
[{"archer-supreme", agent_data}] = :ets.lookup(:agent_registry, "archer-supreme")

# Count entries
count = :ets.info(:agent_registry, :size)

# Pattern matching with match/2
results = :ets.match(:agent_registry, {:"$1", %{level: :l3, domain: :"$2"}})
# => [["archer-supreme", :tactical], ["blue-commander", :defense]]
```

### Ordered Set for Range Queries

```elixir
# Ordered set for time-series quality scores
:ets.new(:quality_history, [:named_table, :ordered_set, :public])

# Insert timestamped scores
:ets.insert(:quality_history, {~U[2026-01-15 10:00:00Z], 98.5})
:ets.insert(:quality_history, {~U[2026-01-16 10:00:00Z], 99.2})
:ets.insert(:quality_history, {~U[2026-01-17 10:00:00Z], 100.0})

# Range query: all scores after a given date
start_key = ~U[2026-01-16 00:00:00Z]
:ets.select(:quality_history, [
  {{:"$1", :"$2"}, [{:>=, :"$1", start_key}], [{{:"$1", :"$2"}}]}
])
```

### ETS with Heir for Fault Tolerance

```elixir
defmodule Prismatic.ResilientCache do
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    table = :ets.new(:resilient_cache, [
      :named_table,
      :set,
      :public,
      {:heir, find_supervisor(), :cache_inherited}
    ])

    {:ok, %{table: table}}
  end

  defp find_supervisor do
    # Heir is the supervisor, ensuring table survives worker crashes
    Process.whereis(Prismatic.CacheSupervisor)
  end
end
```

## Best Practices

**Table Ownership**: Always assign ETS table ownership to a long-lived process such as a supervisor or dedicated table manager. Never create tables in short-lived processes without an heir.

**Concurrency Tuning**: Enable `read_concurrency: true` for tables with many concurrent readers and infrequent writes. Enable `write_concurrency: true` when multiple processes write frequently. Both options add memory overhead, so only enable when the access pattern justifies it.

**Named vs. Reference Tables**: Use named tables (`:named_table`) for globally accessible registries and caches. Use table references (returned by `:ets.new/2`) for tables scoped to specific subsystems where global naming would cause collisions.

**Memory Monitoring**: Regularly check table memory usage with `:ets.info(table, :memory)` multiplied by the word size. Set up telemetry alerts for tables that grow beyond expected bounds.

**Batch Operations**: Use `:ets.insert/2` with a list of tuples for bulk inserts instead of individual insert calls. This reduces the number of table lock acquisitions.

**Select over Match**: Prefer `:ets.select/2` with compiled match specifications over `:ets.match/2` for complex queries, as match specifications support guards and can filter server-side.

## Common Pitfalls

**Process Death Destroys Tables**: The most common ETS mistake is creating a table in a worker process without setting up an heir. When the process crashes and restarts, the table and all its data are lost. Always use the heir mechanism or create tables in supervisor processes.

**Unbounded Growth**: ETS tables do not have built-in size limits or TTL mechanisms. Without explicit cleanup logic, tables can grow until they consume all available memory. Implement periodic cleanup or TTL-based eviction.

**Deep Copy Overhead**: Every read from and write to ETS involves a deep copy of the stored term. Storing very large maps or deeply nested structures in ETS and reading them frequently can cause significant memory allocation pressure and garbage collection in the reading processes.

**False Sharing with write_concurrency**: Enabling `write_concurrency` does not make individual operations atomic across multiple keys. If business logic requires atomicity across multiple ETS operations, use a GenServer to serialize the compound operation.

**Match Specification Complexity**: Overly complex match specifications can be difficult to debug. The `:ets.fun2ms/1` macro (available via `ex2ms` library in Elixir) helps convert anonymous functions to match specifications, but it has limitations with complex guards.

## Related Concepts

- [GenServer](@/glossary/genserver.md) - Processes that own and manage ETS tables, providing serialized write access
- [Adapter Pattern](@/glossary/adapter-pattern.md) - Storage abstraction including the `prismatic_storage_ets` adapter
- [OTP](@/glossary/otp.md) - Framework providing ETS as a built-in capability of the BEAM runtime
- [Meilisearch](@/glossary/meilisearch.md) - Full-text search engine complementing ETS caching for content discovery
- [KuzuDB](@/glossary/kuzudb.md) - Graph database complementing ETS for relationship-heavy queries
- [Mnesia](@/glossary/mnesia.md) - Distributed database built on top of ETS with persistence and replication
- [Redis](@/glossary/redis.md) - External in-memory store used when data must be shared across VM instances
- [BEAM](@/glossary/beam.md) - Virtual machine providing the ETS subsystem as a core runtime feature

## See Also

- [prismatic_storage_ets](../../../apps/prismatic_storage_ets/README.md) -- ETS storage adapter implementation
- [prismatic_storage_core](../../../apps/prismatic_storage_core/README.md) -- KeyValue behaviour implemented by ETS adapter
- [prismatic_agents](../../../apps/prismatic_agents/README.md) -- Agent registry backed by ETS
- [prismatic_api](../../../apps/prismatic_api/README.md) -- API endpoint registry stored in ETS
- [prismatic_claude](../../../apps/prismatic_claude/README.md) -- Stack conversation frames stored in ETS
- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Apps](@/apps/_index.md) -- Umbrella applications using ETS across the platform

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)