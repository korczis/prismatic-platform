# ETS Storage Pattern

---
pattern-spec: |
  name: ets-storage
  version: "1.0.0"
  domain: performance
  complexity: intermediate
  maturity: production
  performance: high
  use_cases:
    - High-frequency data access
    - Concurrent read workloads
    - In-memory caching
    - Lookup tables
    - Session storage
  anti_patterns:
    - GenServer state for large datasets
    - Synchronous data access bottlenecks
    - Process mailbox queuing
    - Memory leaks from unbounded growth
  dependencies:
    - ETS (ERTS)
    - OTP supervision
  tags: [ets, performance, concurrent-access, caching, in-memory]
---

## Pattern Overview

The ETS Storage pattern leverages Erlang Term Storage (ETS) for high-performance, concurrent data access while maintaining OTP principles through GenServer lifecycle management. It provides O(1) lookups with read concurrency.

## Core Architecture

```
Application Layer
├── Client API (Direct ETS access)
├── GenServer (Lifecycle & metadata)
├── ETS Tables (Data storage)
└── Telemetry (Observability)
```

## Implementation Template

### Basic ETS GenServer

```elixir
defmodule MyApp.ETSStorage do
  use GenServer
  require Logger

  # Table configuration
  @table_name :my_app_storage
  @table_options [
    :set,                    # Unique keys
    :named_table,           # Global access by name
    :public,                # Cross-process access
    read_concurrency: true  # Optimize for reads
  ]

  defstruct [
    :table_ref,
    :record_count,
    :last_update
  ]

  ## Client API (Direct ETS access for performance)

  @spec get(term()) :: {:ok, term()} | {:error, :not_found}
  def get(key) do
    case :ets.lookup(@table_name, key) do
      [{^key, value}] -> {:ok, value}
      [] -> {:error, :not_found}
    end
  rescue
    ArgumentError -> {:error, :not_found}
  end

  @spec put(term(), term()) :: :ok
  def put(key, value) do
    :ets.insert(@table_name, {key, value})
    GenServer.cast(__MODULE__, {:increment_count, 1})
    :ok
  rescue
    ArgumentError -> {:error, :table_not_found}
  end

  @spec delete(term()) :: :ok
  def delete(key) do
    case :ets.delete(@table_name, key) do
      true ->
        GenServer.cast(__MODULE__, {:increment_count, -1})
        :ok
      false ->
        :ok
    end
  rescue
    ArgumentError -> {:error, :table_not_found}
  end

  @spec list(keyword()) :: [term()]
  def list(opts \\ []) do
    limit = Keyword.get(opts, :limit, :infinity)

    @table_name
    |> :ets.tab2list()
    |> Enum.map(fn {_key, value} -> value end)
    |> apply_limit(limit)
  rescue
    ArgumentError -> []
  end

  @spec size() :: non_neg_integer()
  def size do
    try do
      :ets.info(@table_name, :size)
    rescue
      ArgumentError -> 0
    end
  end

  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  ## GenServer Callbacks

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Logger.info("Starting #{__MODULE__} with ETS storage")

    # Create ETS table
    table_ref = :ets.new(@table_name, @table_options)

    state = %__MODULE__{
      table_ref: table_ref,
      record_count: 0,
      last_update: DateTime.utc_now()
    }

    {:ok, state}
  end

  @impl true
  def handle_cast({:increment_count, delta}, state) do
    new_count = max(0, state.record_count + delta)
    new_state = %{state |
      record_count: new_count,
      last_update: DateTime.utc_now()
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      table_size: :ets.info(@table_name, :size),
      memory_words: :ets.info(@table_name, :memory),
      record_count: state.record_count,
      last_update: state.last_update,
      table_type: :ets.info(@table_name, :type),
      table_protection: :ets.info(@table_name, :protection)
    }

    {:reply, stats, state}
  end

  @impl true
  def terminate(_reason, _state) do
    # ETS table is automatically deleted when owner process dies
    Logger.info("#{__MODULE__} terminating, ETS table will be cleaned up")
    :ok
  end

  ## Private Functions

  defp apply_limit(data, :infinity), do: data
  defp apply_limit(data, limit) when is_integer(limit) and limit > 0 do
    Enum.take(data, limit)
  end
end
```

### Advanced ETS Configuration

```elixir
defmodule MyApp.AdvancedETSStorage do
  # Multiple table types for different use cases
  @main_table :app_main_data
  @index_table :app_index_data
  @cache_table :app_cache_data

  def init(_opts) do
    # Main data table - unique keys, read optimized
    main_table = :ets.new(@main_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true
    ])

    # Index table - multiple values per key
    index_table = :ets.new(@index_table, [
      :bag,                   # Allow duplicate keys
      :named_table,
      :public,
      read_concurrency: true
    ])

    # Cache table - with automatic expiration
    cache_table = :ets.new(@cache_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true  # High write throughput
    ])

    state = %{
      main_table: main_table,
      index_table: index_table,
      cache_table: cache_table
    }

    # Setup cache expiration
    schedule_cache_cleanup()

    {:ok, state}
  end

  # Cache with TTL
  def cache_put(key, value, ttl_seconds) do
    expires_at = System.system_time(:second) + ttl_seconds
    :ets.insert(@cache_table, {key, value, expires_at})
  end

  def cache_get(key) do
    now = System.system_time(:second)

    case :ets.lookup(@cache_table, key) do
      [{^key, value, expires_at}] when expires_at > now ->
        {:ok, value}
      [{^key, _value, _expires_at}] ->
        # Expired, clean up
        :ets.delete(@cache_table, key)
        {:error, :not_found}
      [] ->
        {:error, :not_found}
    end
  end

  # Index operations for :bag table
  def add_index(tag, record_id) do
    :ets.insert(@index_table, {tag, record_id})
  end

  def find_by_tag(tag) do
    :ets.lookup(@index_table, tag)
    |> Enum.map(fn {^tag, record_id} -> record_id end)
  end
end
```

## Performance Optimization Patterns

### Memory-Efficient Storage

```elixir
# Compressed storage for large datasets
def create_compressed_table(name) do
  :ets.new(name, [
    :set,
    :named_table,
    :public,
    compressed: true,        # Trade CPU for memory
    read_concurrency: true
  ])
end

# Record structure optimization
defmodule OptimizedRecord do
  # Use tuples for memory efficiency
  defstruct id: nil, data: nil, created_at: nil

  def to_tuple(%__MODULE__{id: id, data: data, created_at: created_at}) do
    {id, data, created_at}
  end

  def from_tuple({id, data, created_at}) do
    %__MODULE__{id: id, data: data, created_at: created_at}
  end
end
```

### Concurrent Access Patterns

```elixir
# Pattern for high-concurrency reads
defmodule ConcurrentETSAccess do
  def batch_lookup(keys) do
    # Parallel lookups for multiple keys
    keys
    |> Task.async_stream(&MyApp.ETSStorage.get/1, max_concurrency: 50)
    |> Enum.map(fn {:ok, result} -> result end)
  end

  def atomic_increment(key, increment \\ 1) do
    # Atomic counter using ETS
    case :ets.update_counter(@table, key, increment, {key, 0}) do
      new_value when is_integer(new_value) ->
        {:ok, new_value}
      error ->
        {:error, error}
    end
  end

  def compare_and_swap(key, expected_value, new_value) do
    # Atomic compare-and-swap operation
    case :ets.lookup(@table, key) do
      [{^key, ^expected_value}] ->
        case :ets.insert_new(@table, {key, new_value}) do
          false ->
            # Key was modified, retry might be needed
            {:error, :concurrent_modification}
          true ->
            {:ok, new_value}
        end
      [{^key, current_value}] ->
        {:error, {:value_mismatch, current_value}}
      [] ->
        {:error, :not_found}
    end
  end
end
```

## AIAD Integration Patterns

### Agent Integration

```elixir
# ETS-backed agent for high-performance scenarios
defmodule MyApp.ETSAgent do
  @behaviour PrismaticAgents.AgentBehaviour

  def execute(%{action: "store", key: key, value: value}) do
    case MyApp.ETSStorage.put(key, value) do
      :ok ->
        {:ok, %{status: "stored", key: key}}
      error ->
        {:error, "Storage failed: #{inspect(error)}"}
    end
  end

  def execute(%{action: "retrieve", key: key}) do
    case MyApp.ETSStorage.get(key) do
      {:ok, value} ->
        {:ok, %{key: key, value: value}}
      {:error, :not_found} ->
        {:error, "Key not found: #{key}"}
    end
  end

  def execute(%{action: "stats"}) do
    stats = MyApp.ETSStorage.stats()
    {:ok, stats}
  end
end
```

### Command Integration

```elixir
# Mix task for ETS management
defmodule Mix.Tasks.EtsManager do
  use Mix.Task

  def run(["stats" | _]) do
    Mix.Task.run("app.start")
    stats = MyApp.ETSStorage.stats()

    Mix.shell().info("📊 ETS Storage Statistics")
    Mix.shell().info("Table Size: #{stats.table_size}")
    Mix.shell().info("Memory Usage: #{format_memory(stats.memory_words)}")
    Mix.shell().info("Last Update: #{stats.last_update}")
  end

  def run(["dump", table_name | _]) do
    Mix.Task.run("app.start")

    table_atom = String.to_existing_atom(table_name)
    entries = :ets.tab2list(table_atom)

    Mix.shell().info("Contents of #{table_name}:")
    for {key, value} <- entries do
      Mix.shell().info("  #{inspect(key)} => #{inspect(value)}")
    end
  end

  def run(["clear", table_name | _]) do
    Mix.Task.run("app.start")

    table_atom = String.to_existing_atom(table_name)
    :ets.delete_all_objects(table_atom)

    Mix.shell().info("✅ Cleared all objects from #{table_name}")
  end
end
```

## Testing Strategies

### Unit Testing

```elixir
defmodule MyApp.ETSStorageTest do
  use ExUnit.Case, async: true

  setup do
    # Each test gets its own ETS storage process
    {:ok, pid} = MyApp.ETSStorage.start_link()
    %{storage: pid}
  end

  test "basic put and get operations", %{storage: _pid} do
    assert :ok = MyApp.ETSStorage.put("key1", "value1")
    assert {:ok, "value1"} = MyApp.ETSStorage.get("key1")
    assert {:error, :not_found} = MyApp.ETSStorage.get("nonexistent")
  end

  test "list operations with limits" do
    for i <- 1..100 do
      MyApp.ETSStorage.put("key#{i}", "value#{i}")
    end

    all_items = MyApp.ETSStorage.list()
    assert length(all_items) == 100

    limited_items = MyApp.ETSStorage.list(limit: 10)
    assert length(limited_items) == 10
  end

  test "concurrent access from multiple processes" do
    # Spawn multiple writers
    writers = for i <- 1..10 do
      Task.async(fn ->
        for j <- 1..10 do
          MyApp.ETSStorage.put("writer#{i}_key#{j}", "value#{j}")
        end
      end)
    end

    # Spawn readers
    readers = for i <- 1..5 do
      Task.async(fn ->
        Enum.map(1..20, fn j ->
          MyApp.ETSStorage.get("writer#{rem(i, 10) + 1}_key#{j}")
        end)
      end)
    end

    # Wait for all tasks
    Task.await_many(writers ++ readers)

    # Verify final state
    assert MyApp.ETSStorage.size() == 100
  end
end
```

### Property-Based Testing

```elixir
defmodule MyApp.ETSStorageProperties do
  use ExUnitProperties

  property "put and get operations are consistent" do
    check all key <- binary(min_length: 1),
              value <- term() do

      {:ok, _pid} = MyApp.ETSStorage.start_link()

      assert :ok = MyApp.ETSStorage.put(key, value)
      assert {:ok, ^value} = MyApp.ETSStorage.get(key)
    end
  end

  property "size increases with puts and decreases with deletes" do
    check all operations <- list_of(ets_operation(), max_length: 50) do

      {:ok, _pid} = MyApp.ETSStorage.start_link()

      {final_size, expected_keys} =
        Enum.reduce(operations, {0, MapSet.new()}, fn
          {:put, key, _value}, {size, keys} ->
            MyApp.ETSStorage.put(key, "value")
            new_keys = MapSet.put(keys, key)
            {MapSet.size(new_keys), new_keys}

          {:delete, key}, {size, keys} ->
            MyApp.ETSStorage.delete(key)
            new_keys = MapSet.delete(keys, key)
            {MapSet.size(new_keys), new_keys}
        end)

      assert MyApp.ETSStorage.size() == final_size
    end
  end

  defp ets_operation do
    one_of([
      tuple({constant(:put), binary(), term()}),
      tuple({constant(:delete), binary()})
    ])
  end
end
```

## Monitoring and Observability

### Telemetry Integration

```elixir
defmodule MyApp.ETSStorage.Telemetry do
  def emit_operation_metrics(operation, key, duration_μs) do
    :telemetry.execute(
      [:my_app, :ets_storage, :operation],
      %{duration_microseconds: duration_μs},
      %{operation: operation, key_hash: hash_key(key)}
    )
  end

  def emit_size_metrics(table_name) do
    size = :ets.info(table_name, :size)
    memory = :ets.info(table_name, :memory)

    :telemetry.execute(
      [:my_app, :ets_storage, :size],
      %{size: size, memory_words: memory},
      %{table: table_name}
    )
  end

  defp hash_key(key) do
    # Hash key for privacy while maintaining debuggability
    :crypto.hash(:md5, :erlang.term_to_binary(key))
    |> Base.encode16()
    |> String.slice(0, 8)
  end
end

# Usage in storage operations
def put(key, value) do
  start_time = System.monotonic_time(:microsecond)
  result = :ets.insert(@table_name, {key, value})
  duration = System.monotonic_time(:microsecond) - start_time

  MyApp.ETSStorage.Telemetry.emit_operation_metrics(:put, key, duration)
  result
end
```

### Health Checks

```elixir
defmodule MyApp.ETSStorage.HealthCheck do
  def health_status do
    checks = [
      {:table_exists, table_exists?()},
      {:table_accessible, table_accessible?()},
      {:memory_within_limits, memory_within_limits?()},
      {:no_table_corruption, no_corruption?()}
    ]

    failed_checks = Enum.filter(checks, fn {_check, status} -> status != :ok end)

    case failed_checks do
      [] -> {:ok, :healthy}
      failures -> {:error, {:unhealthy, failures}}
    end
  end

  defp table_exists? do
    case :ets.whereis(@table_name) do
      :undefined -> {:error, :table_not_found}
      _ref -> :ok
    end
  end

  defp table_accessible? do
    try do
      :ets.info(@table_name, :size)
      :ok
    rescue
      ArgumentError -> {:error, :table_not_accessible}
    end
  end

  defp memory_within_limits? do
    memory_words = :ets.info(@table_name, :memory)
    max_memory_words = Application.get_env(:my_app, :ets_max_memory, 100_000)

    if memory_words <= max_memory_words do
      :ok
    else
      {:error, {:memory_exceeded, memory_words, max_memory_words}}
    end
  end

  defp no_corruption? do
    # Basic corruption check - verify we can read a few entries
    try do
      @table_name
      |> :ets.first()
      |> case do
        :"$end_of_table" -> :ok  # Empty table is fine
        key ->
          :ets.lookup(@table_name, key)
          :ok
      end
    rescue
      _ -> {:error, :potential_corruption}
    end
  end
end
```

## Anti-Patterns and Common Mistakes

### ❌ Avoid These Patterns

```elixir
# DON'T: Use GenServer for data access (creates bottleneck)
def bad_get(key) do
  GenServer.call(MyStorage, {:get, key})
end

# DON'T: Store ETS data in GenServer state (memory duplication)
def handle_call({:get_all}, _from, state) do
  all_data = :ets.tab2list(@table) ++ state.cached_data  # BAD
  {:reply, all_data, state}
end

# DON'T: Ignore ETS table ownership (will lose data on process death)
def create_unmanaged_table do
  :ets.new(:my_table, [:named_table, :public])  # No owner supervision
end

# DON'T: Use ETS for write-heavy workloads without consideration
def bad_counter_increment(key) do
  # This pattern can cause contention
  case :ets.lookup(@table, key) do
    [{^key, count}] ->
      :ets.insert(@table, {key, count + 1})
    [] ->
      :ets.insert(@table, {key, 1})
  end
end
```

### ✅ Correct Implementations

```elixir
# DO: Direct ETS access for performance
def good_get(key) do
  case :ets.lookup(@table, key) do
    [{^key, value}] -> {:ok, value}
    [] -> {:error, :not_found}
  end
end

# DO: Use GenServer only for metadata and lifecycle
defstruct [:table_ref, :stats, :config]  # Minimal state

# DO: Proper table ownership through GenServer
def init(_opts) do
  table_ref = :ets.new(@table, [:set, :named_table, :public])
  {:ok, %{table_ref: table_ref}}
end

# DO: Use ETS atomic operations for counters
def good_counter_increment(key) do
  :ets.update_counter(@table, key, 1, {key, 0})
end
```

## Usage Guidelines

### When to Use ETS Storage Pattern

✅ **Perfect For:**
- Lookup tables and caches
- Session storage
- Configuration data
- Metrics and counters
- Real-time data that doesn't need persistence
- Read-heavy workloads with concurrent access

❌ **Not Suitable For:**
- Data that must survive process restarts
- Large binary data (use files or databases)
- Complex queries (use databases)
- Write-heavy transactional workloads
- Data requiring ACID properties

### Performance Considerations

| Operation | ETS Performance | Alternative |
|-----------|----------------|-------------|
| Key lookup | O(1) - ~0.1μs | GenServer call: ~2μs |
| Insert | O(1) - ~0.2μs | Database: ~1000μs |
| Scan all | O(n) - linear | Database: Depends on indexes |
| Memory usage | Efficient | Heap usage in GenServer |

## Related AIAD Patterns

- [ResourceRegistry Pattern](.aiad/patterns/resource-registry.pattern.md)
- [Dynamic Loading Pattern](.aiad/patterns/dynamic-loading.pattern.md)
- [Hot Reload Pattern](.aiad/patterns/hot-reload.pattern.md)
- [Telemetry Integration Pattern](.aiad/patterns/telemetry-integration.pattern.md)

---

**Pattern Reference**: `apps/prismatic_claude/lib/prismatic_claude/resource_registry.ex`
**Documentation**: [ETS GenServer Pattern](../../docs/patterns/ets-genserver.md)
**Last Updated**: 2026-02-23