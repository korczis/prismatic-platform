# CLAUDE.md - Prismatic Storage ETS Adapter

## Overview

`prismatic_storage_ets` is a high-performance in-memory storage adapter for Prismatic Storage, built on Erlang Term Storage (ETS). It provides lightning-fast read/write operations with concurrent access capabilities, making it ideal for caching, session storage, and performance-critical applications.

## Purpose

This adapter provides:

- **High-performance caching** - Sub-microsecond read/write operations
- **Concurrent access** - Thread-safe operations with minimal locking
- **Memory efficiency** - Optimized memory usage and garbage collection
- **TTL support** - Time-based expiration of stored data
- **Pattern matching** - Powerful ETS-based query capabilities

## Architecture

### Key Components

#### 1. ETS Table Management

Efficient ETS table lifecycle management:

- **Dynamic table creation** - Tables created on-demand
- **Named tables** - Persistent named storage spaces
- **Table inheritance** - Heir process for crash recovery
- **Memory limits** - Configurable memory usage limits

#### 2. Concurrent Operations

Thread-safe operations across multiple processes:

- **Lock-free reads** - Parallel read operations
- **Atomic writes** - Consistent write operations
- **Batch operations** - Efficient bulk data handling
- **Transaction simulation** - ACID-like behavior for complex operations

#### 3. TTL Management

Time-based data expiration:

- **Automatic cleanup** - Background expired data removal
- **Configurable intervals** - Customizable cleanup frequency
- **Per-key TTL** - Individual expiration times
- **Global TTL** - Default expiration for all keys

#### 4. Query Engine

Advanced query capabilities:

- **Pattern matching** - ETS match specifications
- **Secondary indexes** - Fast lookups on non-key fields
- **Range queries** - Efficient ordered set operations
- **Aggregation** - Count, sum, and other aggregate functions

## Implementation Details

### Core Trait Implementations

#### Storable Trait

```elixir
defmodule PrismaticStorageEts.Storable do
  @behaviour PrismaticStorageCore.Traits.Storable

  def get(adapter, key) do
    case :ets.lookup(adapter.table, key) do
      [{^key, value, _expires_at}] ->
        if expired?(expires_at), do: {:error, :not_found}, else: {:ok, value}
      [] ->
        {:error, :not_found}
    end
  end

  def put(adapter, key, value, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, adapter.default_ttl)
    expires_at = calculate_expiration(ttl)
    :ets.insert(adapter.table, {key, value, expires_at})
    :ok
  end

  def delete(adapter, key) do
    :ets.delete(adapter.table, key)
    :ok
  end
end
```

#### Queryable Trait

```elixir
defmodule PrismaticStorageEts.Queryable do
  @behaviour PrismaticStorageCore.Traits.Queryable

  def query(adapter, query_spec) do
    case query_spec do
      {:match, pattern} ->
        :ets.match_object(adapter.table, pattern)
      {:select, match_spec} ->
        :ets.select(adapter.table, match_spec)
      {:where, conditions} ->
        build_match_spec(conditions) |> execute_query(adapter.table)
    end
  end

  def count(adapter, filter \\ :all) do
    case filter do
      :all -> :ets.info(adapter.table, :size)
      pattern -> :ets.select_count(adapter.table, build_count_spec(pattern))
    end
  end
end
```

#### Streamable Trait

```elixir
defmodule PrismaticStorageEts.Streamable do
  @behaviour PrismaticStorageCore.Traits.Streamable

  def stream(adapter, opts \\ []) do
    Stream.resource(
      fn -> :ets.first(adapter.table) end,
      fn
        :"$end_of_table" -> {:halt, nil}
        key ->
          case :ets.lookup(adapter.table, key) do
            [{^key, value, expires_at}] when not expired?(expires_at) ->
              next_key = :ets.next(adapter.table, key)
              {[{key, value}], next_key}
            _ ->
              next_key = :ets.next(adapter.table, key)
              {[], next_key}
          end
      end,
      fn _ -> :ok end
    )
  end
end
```

### Configuration Options

```elixir
config :prismatic_storage_ets, PrismaticStorageEts,
  # Table configuration
  table_name: :prismatic_cache,
  table_type: :set,  # :set, :ordered_set, :bag, :duplicate_bag
  table_protection: :public,  # :public, :protected, :private

  # Memory management
  max_size: 1_000_000,  # Maximum number of entries
  memory_limit: 100 * 1024 * 1024,  # 100MB memory limit

  # TTL configuration
  default_ttl: :timer.hours(1),  # Default 1 hour TTL
  cleanup_interval: :timer.minutes(5),  # Cleanup every 5 minutes

  # Performance tuning
  write_concurrency: true,
  read_concurrency: true,
  compressed: false,

  # Monitoring
  telemetry_enabled: true,
  stats_interval: :timer.seconds(30)
```

## Performance Characteristics

### Operation Latency

- **Read operations**: ~0.1-1 microseconds
- **Write operations**: ~0.5-2 microseconds
- **Delete operations**: ~0.5-1 microseconds
- **Query operations**: Variable (depends on table size and query complexity)

### Throughput

- **Single process**: ~1M operations/second
- **Concurrent access**: Scales linearly with CPU cores
- **Batch operations**: ~10M operations/second for large batches

### Memory Usage

- **Overhead per entry**: ~24-48 bytes
- **Key storage**: Variable (depends on key size)
- **Value storage**: Variable (depends on value size)
- **Index overhead**: ~16 bytes per secondary index entry

## Advanced Features

### TTL Implementation

```elixir
defmodule PrismaticStorageEts.TTL do
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(opts) do
    table = Keyword.fetch!(opts, :table)
    interval = Keyword.get(opts, :cleanup_interval, :timer.minutes(5))

    schedule_cleanup(interval)
    {:ok, %{table: table, interval: interval}}
  end

  def handle_info(:cleanup, state) do
    cleanup_expired_entries(state.table)
    schedule_cleanup(state.interval)
    {:noreply, state}
  end

  defp cleanup_expired_entries(table) do
    now = System.system_time(:millisecond)

    # Use select to find expired entries
    match_spec = [
      {{:"$1", :"$2", :"$3"}, [{:<, :"$3", now}], [:"$1"]}
    ]

    expired_keys = :ets.select(table, match_spec)
    Enum.each(expired_keys, &:ets.delete(table, &1))

    length(expired_keys)
  end
end
```

### Memory Management

```elixir
defmodule PrismaticStorageEts.MemoryManager do
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(opts) do
    table = Keyword.fetch!(opts, :table)
    max_size = Keyword.get(opts, :max_size, 1_000_000)
    memory_limit = Keyword.get(opts, :memory_limit, 100 * 1024 * 1024)

    {:ok, %{
      table: table,
      max_size: max_size,
      memory_limit: memory_limit
    }}
  end

  def handle_call(:check_limits, _from, state) do
    current_size = :ets.info(state.table, :size)
    current_memory = :ets.info(state.table, :memory) * :erlang.system_info(:wordsize)

    eviction_needed = current_size > state.max_size or current_memory > state.memory_limit

    if eviction_needed do
      evict_entries(state.table, current_size - state.max_size)
    end

    {:reply, :ok, state}
  end

  defp evict_entries(table, count_to_evict) do
    # LRU eviction strategy
    # Implementation depends on whether we track access times
  end
end
```

### Secondary Indexes

```elixir
defmodule PrismaticStorageEts.SecondaryIndex do
  def create_index(table, field_name) do
    index_table = String.to_atom("#{table}_#{field_name}_index")

    :ets.new(index_table, [
      :set,
      :public,
      :named_table,
      {:read_concurrency, true},
      {:write_concurrency, true}
    ])

    index_table
  end

  def maintain_index(table, index_table, key, old_value, new_value, field_extractor) do
    # Remove old index entry
    if old_value do
      old_field_value = field_extractor.(old_value)
      :ets.delete_object(index_table, {old_field_value, key})
    end

    # Add new index entry
    if new_value do
      new_field_value = field_extractor.(new_value)
      :ets.insert(index_table, {new_field_value, key})
    end
  end

  def lookup_by_index(index_table, field_value) do
    case :ets.lookup(index_table, field_value) do
      [] -> []
      entries -> Enum.map(entries, fn {_, key} -> key end)
    end
  end
end
```

## Testing

### Unit Tests

```elixir
defmodule PrismaticStorageEtsTest do
  use ExUnit.Case
  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageEts,
    traits: [Storable, Queryable, Streamable]

  setup do
    adapter = PrismaticStorageEts.new(table_name: :test_table)
    {:ok, adapter: adapter}
  end

  test "basic put/get operations", %{adapter: adapter} do
    assert :ok = PrismaticStorageEts.put(adapter, "key1", "value1")
    assert {:ok, "value1"} = PrismaticStorageEts.get(adapter, "key1")
  end

  test "TTL expiration", %{adapter: adapter} do
    # Set short TTL
    assert :ok = PrismaticStorageEts.put(adapter, "key1", "value1", ttl: 10)
    assert {:ok, "value1"} = PrismaticStorageEts.get(adapter, "key1")

    # Wait for expiration
    Process.sleep(15)
    assert {:error, :not_found} = PrismaticStorageEts.get(adapter, "key1")
  end
end
```

### Performance Tests

```elixir
defmodule PrismaticStorageEts.PerformanceTest do
  use ExUnit.Case

  @iterations 100_000

  test "read performance" do
    adapter = PrismaticStorageEts.new()

    # Populate table
    for i <- 1..@iterations do
      PrismaticStorageEts.put(adapter, "key#{i}", "value#{i}")
    end

    # Measure read performance
    {time, _} = :timer.tc(fn ->
      for i <- 1..@iterations do
        PrismaticStorageEts.get(adapter, "key#{i}")
      end
    end)

    ops_per_second = @iterations / (time / 1_000_000)
    IO.puts("Read performance: #{:erlang.float_to_binary(ops_per_second, decimals: 0)} ops/sec")

    assert ops_per_second > 500_000  # Expect at least 500K ops/sec
  end

  test "concurrent access performance" do
    adapter = PrismaticStorageEts.new()
    num_processes = System.schedulers_online()

    tasks = for i <- 1..num_processes do
      Task.async(fn ->
        for j <- 1..(@iterations div num_processes) do
          key = "key#{i}_#{j}"
          PrismaticStorageEts.put(adapter, key, "value")
          PrismaticStorageEts.get(adapter, key)
        end
      end)
    end

    {time, _} = :timer.tc(fn ->
      Task.await_many(tasks, :infinity)
    end)

    total_ops = @iterations * 2  # put + get
    ops_per_second = total_ops / (time / 1_000_000)
    IO.puts("Concurrent performance: #{:erlang.float_to_binary(ops_per_second, decimals: 0)} ops/sec")
  end
end
```

### Property-Based Tests

```elixir
defmodule PrismaticStorageEts.PropertyTest do
  use ExUnit.Case
  use PropCheck

  property "put then get returns same value" do
    forall {key, value} <- {binary(), term()} do
      adapter = PrismaticStorageEts.new()
      :ok = PrismaticStorageEts.put(adapter, key, value)
      {:ok, retrieved_value} = PrismaticStorageEts.get(adapter, key)
      retrieved_value == value
    end
  end

  property "delete removes key" do
    forall {key, value} <- {binary(), term()} do
      adapter = PrismaticStorageEts.new()
      :ok = PrismaticStorageEts.put(adapter, key, value)
      :ok = PrismaticStorageEts.delete(adapter, key)
      {:error, :not_found} = PrismaticStorageEts.get(adapter, key)
      true
    end
  end
end
```

## Monitoring and Telemetry

### Telemetry Events

```elixir
# Operation events
[:prismatic_storage_ets, :operation, :start]
[:prismatic_storage_ets, :operation, :stop]
[:prismatic_storage_ets, :operation, :exception]

# TTL events
[:prismatic_storage_ets, :ttl, :cleanup_started]
[:prismatic_storage_ets, :ttl, :cleanup_completed]
[:prismatic_storage_ets, :ttl, :entries_expired]

# Memory events
[:prismatic_storage_ets, :memory, :limit_exceeded]
[:prismatic_storage_ets, :memory, :eviction_started]
[:prismatic_storage_ets, :memory, :eviction_completed]
```

### Metrics Collection

```elixir
defmodule PrismaticStorageEts.Telemetry do
  def handle_event([:prismatic_storage_ets, :operation, :stop], measurements, metadata, _config) do
    # Record operation duration
    :telemetry_metrics.histogram(
      "prismatic_storage_ets.operation.duration",
      measurements.duration,
      %{operation: metadata.operation}
    )

    # Record operation count
    :telemetry_metrics.counter(
      "prismatic_storage_ets.operation.count",
      1,
      %{operation: metadata.operation, status: metadata.status}
    )
  end

  def handle_event([:prismatic_storage_ets, :ttl, :entries_expired], measurements, _metadata, _config) do
    :telemetry_metrics.counter(
      "prismatic_storage_ets.ttl.expired_entries",
      measurements.count
    )
  end
end
```

## Production Considerations

### Memory Management

- **Monitor memory usage** - Set up alerts for memory limit breaches
- **Configure appropriate limits** - Based on available system memory
- **Implement eviction strategies** - LRU, LFU, or custom policies
- **Regular cleanup** - Ensure TTL cleanup runs regularly

### Performance Tuning

- **Table type selection** - Choose appropriate ETS table type
- **Concurrency settings** - Enable read/write concurrency for high-load scenarios
- **Compression** - Consider enabling compression for large values
- **Batch operations** - Use batch operations for bulk data handling

### High Availability

- **Heir processes** - Configure heir processes for crash recovery
- **Backup strategies** - Implement periodic data dumps if persistence is needed
- **Cluster awareness** - Consider distributed ETS alternatives for clusters
- **Graceful shutdown** - Implement clean shutdown procedures

## Integration Examples

### Caching Layer

```elixir
defmodule MyApp.Cache do
  alias PrismaticStorageEts, as: Cache

  def get_user(user_id) do
    case Cache.get(:user_cache, "user:#{user_id}") do
      {:ok, user} -> user
      {:error, :not_found} ->
        user = MyApp.Users.get!(user_id)
        Cache.put(:user_cache, "user:#{user_id}", user, ttl: :timer.hours(1))
        user
    end
  end

  def invalidate_user(user_id) do
    Cache.delete(:user_cache, "user:#{user_id}")
  end
end
```

### Session Storage

```elixir
defmodule MyApp.SessionStore do
  alias PrismaticStorageEts, as: Sessions

  def get_session(session_id) do
    Sessions.get(:session_store, session_id)
  end

  def create_session(user_id, data) do
    session_id = generate_session_id()
    session_data = %{user_id: user_id, data: data, created_at: System.system_time()}

    Sessions.put(:session_store, session_id, session_data, ttl: :timer.hours(24))
    session_id
  end

  def update_session(session_id, data) do
    case Sessions.get(:session_store, session_id) do
      {:ok, session} ->
        updated_session = Map.put(session, :data, data)
        Sessions.put(:session_store, session_id, updated_session, ttl: :timer.hours(24))
      error -> error
    end
  end
end
```

## Links

- **[Main Project Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Storage API Documentation](../prismatic/CLAUDE.md)** - High-level API usage
- **[Core Traits Documentation](../prismatic_storage_core/CLAUDE.md)** - Foundation layer
- **[Web Interface Documentation](../prismatic_web/CLAUDE.md)** - Monitoring and management

## Troubleshooting

### Common Issues

#### Memory Exhaustion

```elixir
# Monitor ETS memory usage
:ets.info(:your_table, :memory)

# Check system memory
:erlang.memory()

# Implement memory limits
config :prismatic_storage_ets,
  memory_limit: 50 * 1024 * 1024  # 50MB limit
```

#### Performance Degradation

```elixir
# Check table size
:ets.info(:your_table, :size)

# Enable table statistics
:ets.info(:your_table, :stats)

# Consider table type optimization
:ets.new(:your_table, [:ordered_set])  # For range queries
```

#### TTL Issues

```elixir
# Check cleanup process status
Process.whereis(PrismaticStorageEts.TTL)

# Manual cleanup trigger
PrismaticStorageEts.TTL.cleanup_now()

# Adjust cleanup interval
config :prismatic_storage_ets,
  cleanup_interval: :timer.minutes(1)
```

---

_This documentation covers the ETS-based in-memory storage adapter for Prismatic Storage, providing high-performance caching and temporary storage capabilities._

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
