# Prismatic Storage ETS — Vysokovýkonný in-memory adaptér

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

## 🇨🇿 Manažerské shrnutí

`prismatic_storage_ets` je **ultra-rychlý in-memory adaptér** pro Prismatic Storage, postavený nad Erlang Term Storage (ETS) — bitvami prověřeným úložištěm v jádru BEAM VM. Operace probíhají v rámci paměti procesu Erlangu, což znamená **sub-mikrosekundové čtení** (~0,1–1 μs) a propustnost okolo milionu operací za sekundu na jediné jádro. Adaptér implementuje traits `Storable`, `Queryable` a `Streamable` — pro persistentní storage chybí (ETS data zmizí při restartu uzlu).

**Kdy ho použít:** primárním účelem je **horká cache pro často čtená data** (uživatelské sessions, krátkodobé authenticační tokeny, výsledky drahých výpočtů, rate limiting čítače) a in-process výkonová akcelerace nad pomalejšími backendy. V cache-aside vzoru se nejprve dotáže ETS; při miss se data načtou z PostgreSQL a uloží do ETS s TTL. Typická konfigurace v platform routingu: `read_preferences: [:ets, :ecto]`, `write_targets: [:ets, :ecto]` — write-through cache.

**Klíčové vlastnosti:** TTL podpora s automatickým úklidem expirovaných záznamů (background GenServer s konfigurovatelným intervalem), pattern matching přes ETS match specifications, sekundární indexy pro rychlé vyhledávání podle non-key atributů, eviction policy LRU při překročení paměťových limitů, plná souběžnost při zapnutém `read_concurrency` + `write_concurrency`.

**Limity:** ETS je **lokální v rámci jednoho BEAM uzlu** — pro distribuované cachování přes cluster použijte `prismatic_storage_redis`. Velikost dat je omezena RAM uzlu; doporučené konfigurovat `max_size` a `memory_limit`. Pro perzistenci je nutné kombinovat s Ecto write-target.

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Original English content

# Prismatic Storage ETS - High-Performance In-Memory Adapter
## Abstract

ETS (Erlang Term Storage) in-memory key-value storage backend for distributed caching and real-time data access.

A high-performance in-memory storage adapter for Prismatic Storage, built on Erlang Term Storage (ETS). This adapter provides lightning-fast read/write operations with concurrent access capabilities, making it ideal for caching, session storage, and performance-critical applications.

[![Hex Version](https://img.shields.io/hexpm/v/prismatic_storage_ets.svg)](https://hex.pm/packages/prismatic_storage_ets)
[![Documentation](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/prismatic_storage_ets/)

## Overview

Prismatic Storage ETS leverages Erlang's battle-tested ETS (Erlang Term Storage) system to provide ultra-fast in-memory storage with support for concurrent access, TTL expiration, and advanced query capabilities.

## Key Features

- **⚡ Ultra-Fast Performance** - Sub-microsecond read operations
- **🔄 Concurrent Access** - Thread-safe operations across multiple processes
- **⏰ TTL Support** - Automatic expiration of stored data
- **🔍 Pattern Matching** - Powerful ETS-based query capabilities
- **💾 Memory Efficient** - Optimized memory usage and garbage collection
- **📊 Monitoring** - Built-in telemetry and performance metrics

## Installation

Add `prismatic_storage_ets` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_storage_ets, "~> 0.1.0"}
  ]
end
```elixir

## Quick Start

### Basic Usage

```elixir
# Create an ETS adapter
adapter = PrismaticStorageEts.new([
  table_name: :my_cache,
  max_size: 100_000,
  default_ttl: :timer.hours(1)
])

# Store data
PrismaticStorageEts.put(adapter, "user:123", %{name: "John", email: "john@example.com"})

# Retrieve data
{:ok, user} = PrismaticStorageEts.get(adapter, "user:123")

# Store with custom TTL
PrismaticStorageEts.put(adapter, "session:abc", session_data, ttl: :timer.minutes(30))

# Delete data
PrismaticStorageEts.delete(adapter, "user:123")
```elixir

### Integration with Prismatic Storage

```elixir
# config/config.exs
config :prismatic_storage,
  adapters: [
    cache: {PrismaticStorageEts, [
      table_name: :app_cache,
      max_size: 1_000_000,
      default_ttl: :timer.hours(2)
    ]}
  ]

# Use through unified API
PrismaticStorage.put(:cache, "key", "value")
{:ok, "value"} = PrismaticStorage.get(:cache, "key")
```elixir

## Configuration

### Basic Configuration

```elixir
adapter = PrismaticStorageEts.new([
  # Table settings
  table_name: :my_cache,
  table_type: :set,  # :set, :ordered_set, :bag, :duplicate_bag
  table_protection: :public,  # :public, :protected, :private

  # Memory management
  max_size: 1_000_000,
  memory_limit: 100 * 1024 * 1024,  # 100MB

  # TTL settings
  default_ttl: :timer.hours(1),
  cleanup_interval: :timer.minutes(5),

  # Performance tuning
  write_concurrency: true,
  read_concurrency: true,
  compressed: false
])
```text

### Production Configuration

```elixir
config :prismatic_storage_ets, PrismaticStorageEts,
  # High-performance settings
  table_type: :set,
  write_concurrency: true,
  read_concurrency: true,

  # Memory management
  max_size: 10_000_000,
  memory_limit: 1024 * 1024 * 1024,  # 1GB
  eviction_policy: :lru,

  # TTL management
  default_ttl: :timer.hours(4),
  cleanup_interval: :timer.minutes(2),

  # Monitoring
  telemetry_enabled: true,
  stats_interval: :timer.seconds(30)
```text

## Core Operations

### Basic CRUD Operations

```elixir
# Store data
:ok = PrismaticStorageEts.put(adapter, "key", "value")

# Store with TTL
:ok = PrismaticStorageEts.put(adapter, "key", "value", ttl: :timer.minutes(30))

# Retrieve data
{:ok, "value"} = PrismaticStorageEts.get(adapter, "key")
{:error, :not_found} = PrismaticStorageEts.get(adapter, "nonexistent")

# Delete data
:ok = PrismaticStorageEts.delete(adapter, "key")
```elixir

### Batch Operations

```elixir
# Batch insert
items = [{"key1", "value1"}, {"key2", "value2"}, {"key3", "value3"}]
:ok = PrismaticStorageEts.put_batch(adapter, items)

# Batch retrieve
keys = ["key1", "key2", "key3"]
{:ok, values} = PrismaticStorageEts.get_batch(adapter, keys)
# Returns: [{"key1", "value1"}, {"key2", "value2"}, {"key3", "value3"}]
```text

### Query Operations

```elixir
# Pattern matching
{:ok, results} = PrismaticStorageEts.query(adapter, {:match, {"user:*", :_, :_}})

# Select with conditions
match_spec = [{{:"$1", :"$2", :"$3"}, [{:>, :"$3", 100}], [:"$1"]}]
{:ok, results} = PrismaticStorageEts.query(adapter, {:select, match_spec})

# Count entries
{:ok, count} = PrismaticStorageEts.count(adapter)
{:ok, filtered_count} = PrismaticStorageEts.count(adapter, {:match, {"user:*", :_, :_}})
```text

### Streaming Operations

```elixir
# Create a stream of all data
stream = PrismaticStorageEts.stream(adapter)

# Process data with Stream functions
stream
|> Stream.filter(fn {key, _value} -> String.starts_with?(key, "user:") end)
|> Stream.map(fn {key, value} -> {key, transform_value(value)} end)
|> Enum.take(100)

# Stream with batch processing
stream
|> Stream.chunk_every(1000)
|> Enum.each(&process_batch/1)
```text

## Performance

### Benchmarks

| Operation | Latency | Throughput |
|-----------|---------|------------|
| Read | ~0.1-1 μs | ~1M ops/sec |
| Write | ~0.5-2 μs | ~800K ops/sec |
| Delete | ~0.5-1 μs | ~900K ops/sec |
| Batch Read (1000) | ~50 μs | ~20M ops/sec |
| Batch Write (1000) | ~100 μs | ~10M ops/sec |

### Performance Characteristics

- **Memory overhead**: ~24-48 bytes per entry
- **Concurrent scalability**: Linear with CPU cores
- **Memory efficiency**: Automatic garbage collection
- **Query performance**: O(1) for key lookups, variable for patterns

## Advanced Features

### TTL (Time To Live)

```elixir
# Set TTL for specific key
PrismaticStorageEts.put(adapter, "session:123", session_data, ttl: :timer.minutes(30))

# Default TTL from configuration
PrismaticStorageEts.put(adapter, "cache:data", data)  # Uses default TTL

# No expiration
PrismaticStorageEts.put(adapter, "permanent:data", data, ttl: :infinity)

# Manual cleanup of expired entries
PrismaticStorageEts.cleanup_expired(adapter)
```text

### Memory Management

```elixir
# Check current memory usage
{:ok, stats} = PrismaticStorageEts.get_stats(adapter)
# %{
#   size: 150_000,
#   memory_bytes: 52_428_800,
#   memory_words: 6_553_600
# }

# Configure memory limits
adapter = PrismaticStorageEts.new([
  max_size: 1_000_000,
  memory_limit: 100 * 1024 * 1024,  # 100MB
  eviction_policy: :lru  # Least Recently Used
])
```text

### Pattern Matching and Queries

```elixir
# Find all user sessions
user_sessions = PrismaticStorageEts.query(adapter, {:match, {"session:*", :_, :_}})

# Complex queries with match specifications
match_spec = [
  {{:"$1", :"$2", :"$3"},  # Pattern: {key, value, expires_at}
   [{:andalso, {:>, :"$3", System.system_time(:millisecond)},  # Not expired
                {:'=:=', {:element, 1, :"$2"}, :"active"}}],      # Status is active
   [:"$1"]}  # Return only keys
]

active_keys = PrismaticStorageEts.query(adapter, {:select, match_spec})
```text

## Use Cases

### Session Storage

```elixir
defmodule MyApp.SessionStore do
  @adapter PrismaticStorageEts.new([
    table_name: :sessions,
    default_ttl: :timer.hours(24)
  ])

  def create_session(user_id, data) do
    session_id = generate_session_id()
    session_data = %{
      user_id: user_id,
      data: data,
      created_at: System.system_time(:millisecond)
    }

    PrismaticStorageEts.put(@adapter, session_id, session_data)
    session_id
  end

  def get_session(session_id) do
    PrismaticStorageEts.get(@adapter, session_id)
  end

  def destroy_session(session_id) do
    PrismaticStorageEts.delete(@adapter, session_id)
  end
end
```text

### Application Cache

```elixir
defmodule MyApp.Cache do
  @cache PrismaticStorageEts.new([
    table_name: :app_cache,
    max_size: 100_000,
    default_ttl: :timer.hours(1)
  ])

  def get_or_compute(key, compute_fn, ttl \\ nil) do
    case PrismaticStorageEts.get(@cache, key) do
      {:ok, value} -> value
      {:error, :not_found} ->
        value = compute_fn.()
        opts = if ttl, do: [ttl: ttl], else: []
        PrismaticStorageEts.put(@cache, key, value, opts)
        value
    end
  end

  def invalidate(key) do
    PrismaticStorageEts.delete(@cache, key)
  end

  def invalidate_pattern(pattern) do
    keys = PrismaticStorageEts.query(@cache, {:match, {pattern, :_, :_}})
    Enum.each(keys, &PrismaticStorageEts.delete(@cache, &1))
  end
end
```elixir

### Rate Limiting

```elixir
defmodule MyApp.RateLimiter do
  @limiter PrismaticStorageEts.new([
    table_name: :rate_limits,
    default_ttl: :timer.minutes(1)
  ])

  def check_rate_limit(identifier, limit, window \\ :timer.minutes(1)) do
    key = "rate_limit:#{identifier}"

    case PrismaticStorageEts.get(@limiter, key) do
      {:ok, count} when count >= limit ->
        {:error, :rate_limit_exceeded}
      {:ok, count} ->
        PrismaticStorageEts.put(@limiter, key, count + 1, ttl: window)
        {:ok, count + 1}
      {:error, :not_found} ->
        PrismaticStorageEts.put(@limiter, key, 1, ttl: window)
        {:ok, 1}
    end
  end
end
```elixir


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

### Unit Tests

```elixir
defmodule MyAppTest do
  use ExUnit.Case

  setup do
    adapter = PrismaticStorageEts.new(table_name: :test_table)
    {:ok, adapter: adapter}
  end

  test "basic operations", %{adapter: adapter} do
    # Test put/get
    assert :ok = PrismaticStorageEts.put(adapter, "key", "value")
    assert {:ok, "value"} = PrismaticStorageEts.get(adapter, "key")

    # Test delete
    assert :ok = PrismaticStorageEts.delete(adapter, "key")
    assert {:error, :not_found} = PrismaticStorageEts.get(adapter, "key")
  end

  test "TTL expiration", %{adapter: adapter} do
    # Set short TTL
    PrismaticStorageEts.put(adapter, "key", "value", ttl: 10)
    assert {:ok, "value"} = PrismaticStorageEts.get(adapter, "key")

    # Wait for expiration
    Process.sleep(15)
    assert {:error, :not_found} = PrismaticStorageEts.get(adapter, "key")
  end
end
```elixir

### Integration Tests

```elixir
defmodule PrismaticStorageEtsIntegrationTest do
  use ExUnit.Case
  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageEts,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ]
end
```elixir

## Monitoring

### Telemetry Events

```elixir
# Operation events
[:prismatic_storage_ets, :operation, :start]
[:prismatic_storage_ets, :operation, :stop]
[:prismatic_storage_ets, :operation, :exception]

# TTL events
[:prismatic_storage_ets, :ttl, :cleanup_started]
[:prismatic_storage_ets, :ttl, :entries_expired]

# Memory events
[:prismatic_storage_ets, :memory, :limit_exceeded]
[:prismatic_storage_ets, :memory, :eviction_completed]
```elixir

### Metrics Integration

```elixir
# Phoenix LiveDashboard integration
defmodule MyApp.Telemetry do
  import Telemetry.Metrics

  def metrics do
    [
      # Operation metrics
      summary("prismatic_storage_ets.operation.duration",
        tags: [:operation],
        unit: {:native, :microsecond}
      ),

      # Memory metrics
      last_value("prismatic_storage_ets.memory.usage",
        unit: :byte
      ),

      # TTL metrics
      counter("prismatic_storage_ets.ttl.expired_entries.count")
    ]
  end
end
```

## Production Considerations

### Memory Management

- **Set appropriate limits** based on available system memory
- **Monitor memory usage** with telemetry and alerts
- **Configure eviction policies** for when limits are reached
- **Regular cleanup** to remove expired entries

### Performance Tuning

- **Enable concurrency** for high-load scenarios
- **Choose appropriate table types** (`:set` vs `:ordered_set`)
- **Use batch operations** for bulk data handling
- **Consider compression** for large values

### High Availability

- **Configure heir processes** for crash recovery
- **Implement backup strategies** if persistence is needed
- **Monitor table health** with regular health checks
- **Plan for graceful degradation** when memory limits are hit

## Dependencies

- `prismatic_storage_core` - Core trait system and protocols
- `telemetry` - Metrics and monitoring (optional)

## Links

- **[Main Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Storage API Documentation](../prismatic_storage/CLAUDE.md)** - Unified storage interface
- **[Core Foundation Documentation](../prismatic_storage_core/CLAUDE.md)** - Trait system
- **[Ecto Adapter Documentation](../prismatic_storage_ecto/CLAUDE.md)** - Database persistence

## AIAD Integration

This adapter provides the **high-performance caching layer** for the AIAD ecosystem with sub-microsecond operations.

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **cache-architect** | Cache strategy design | Domain Expertise |
| **performance-analyst** | Performance tuning | Tactical |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/optimize` | Performance optimization |
| `/health` | System health monitoring |

### Doctrine Compliance

**NO MERCY, NO DOUBTS** doctrine enforcement:
- Sub-microsecond read operations required
- Memory limits strictly enforced
- TTL cleanup must run reliably

---

## License

This project is licensed under the MIT License - see the [LICENSE](../../LICENSE) file for details.

---

_Prismatic Storage ETS provides lightning-fast in-memory storage capabilities with the reliability and performance of Erlang's battle-tested ETS system._

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)

### Used By

Apps that depend on this one:

- [`ai_compliance_audit`](../ai_compliance_audit/README.md)
- [`prismatic`](../prismatic/README.md)
- [`prismatic_cer`](../prismatic_cer/README.md)
- [`prismatic_tracking`](../prismatic_tracking/README.md)

### Sibling Apps — Storage Adapters

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)
- [`prismatic_storage`](../prismatic_storage/README.md)
- [`prismatic_storage_duckdb`](../prismatic_storage_duckdb/README.md)
- [`prismatic_storage_ecto`](../prismatic_storage_ecto/README.md)
- `prismatic_storage_ets` _(this app)_
- [`prismatic_storage_kuzudb`](../prismatic_storage_kuzudb/README.md)
- [`prismatic_storage_meilisearch`](../prismatic_storage_meilisearch/README.md)
- [`prismatic_storage_redis`](../prismatic_storage_redis/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticStorageEts`
- `PrismaticStorageEts.Application`
<!-- /RDME:MODULE-INDEX -->
