# ETS GenServer Pattern

**Pattern Type**: Structural
**Complexity**: Intermediate
**Performance**: High (O(1) lookups)
**Use Case**: High-performance data storage with concurrent reads

## Problem

Applications need fast, concurrent access to large datasets while maintaining OTP supervision and state management capabilities. Traditional GenServer state becomes a bottleneck for concurrent reads and memory usage grows linearly.

## Solution

Combine GenServer for state management and lifecycle control with ETS tables for high-performance concurrent data storage.

## Implementation Template

### GenServer Structure

```elixir
defmodule MyApp.DataRegistry do
  use GenServer
  require Logger

  # ETS table names as module attributes
  @main_table :my_app_main_data
  @index_table :my_app_data_index

  @tables [@main_table, @index_table]

  # State struct for GenServer metadata
  defstruct [
    :main_table,
    :index_table,
    :scan_count,
    :last_update,
    :loaded_records
  ]

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec lookup(term()) :: {:ok, term()} | {:error, :not_found}
  def lookup(key) do
    case :ets.lookup(@main_table, key) do
      [{^key, value}] -> {:ok, value}
      [] -> {:error, :not_found}
    end
  rescue
    ArgumentError -> {:error, :not_found}
  end

  @spec list(keyword()) :: [term()]
  def list(opts \\ []) do
    limit = Keyword.get(opts, :limit, :infinity)
    filter = Keyword.get(opts, :filter)

    @main_table
    |> :ets.tab2list()
    |> Enum.map(fn {_key, value} -> value end)
    |> apply_filter(filter)
    |> apply_limit(limit)
  rescue
    ArgumentError -> []
  end

  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  @spec reload() :: :ok
  def reload do
    GenServer.cast(__MODULE__, :reload)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting #{__MODULE__}")

    # Create ETS tables with optimized settings
    main_table = :ets.new(@main_table, [
      :set,                    # Unique keys
      :named_table,           # Global atom name
      :public,                # Cross-process access
      read_concurrency: true  # Optimize for reads
    ])

    index_table = :ets.new(@index_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true
    ])

    state = %__MODULE__{
      main_table: main_table,
      index_table: index_table,
      scan_count: 0,
      last_update: nil,
      loaded_records: 0
    }

    # Schedule initial data load
    send(self(), :load_data)

    {:ok, state}
  end

  @impl true
  def handle_info(:load_data, state) do
    Logger.info("Loading data into ETS tables...")
    start_time = System.monotonic_time(:millisecond)

    case load_data_from_source() do
      {:ok, data} ->
        populate_tables(data)
        duration = System.monotonic_time(:millisecond) - start_time

        Logger.info("Data loaded: #{length(data)} records in #{duration}ms")

        new_state = %{state |
          scan_count: state.scan_count + 1,
          last_update: DateTime.utc_now(),
          loaded_records: length(data)
        }

        emit_telemetry(length(data), duration)
        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("Failed to load data: #{inspect(reason)}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_cast(:reload, state) do
    send(self(), :load_data)
    {:noreply, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      main_table_size: :ets.info(@main_table, :size),
      index_table_size: :ets.info(@index_table, :size),
      scan_count: state.scan_count,
      last_update: state.last_update,
      loaded_records: state.loaded_records,
      memory_usage: :ets.info(@main_table, :memory) + :ets.info(@index_table, :memory)
    }

    {:reply, stats, state}
  end

  ## Private Functions

  defp load_data_from_source do
    # Implement your data loading logic here
    # Return {:ok, data} or {:error, reason}
    {:ok, []}
  end

  defp populate_tables(data) do
    # Clear existing data
    Enum.each(@tables, &:ets.delete_all_objects/1)

    # Insert new data
    for record <- data do
      :ets.insert(@main_table, {record.id, record})

      # Optional: maintain indexes
      for tag <- record.tags || [] do
        :ets.insert(@index_table, {tag, record.id})
      end
    end
  end

  defp apply_filter(data, nil), do: data
  defp apply_filter(data, filter) when is_function(filter, 1) do
    Enum.filter(data, filter)
  end

  defp apply_limit(data, :infinity), do: data
  defp apply_limit(data, limit) when is_integer(limit) and limit > 0 do
    Enum.take(data, limit)
  end

  defp emit_telemetry(record_count, duration_ms) do
    :telemetry.execute(
      [:my_app, :data_registry, :load_complete],
      %{duration_ms: duration_ms, record_count: record_count},
      %{table_name: @main_table}
    )
  end
end
```

### Health Check Integration

```elixir
@spec health() :: :ok | :error
def health do
  try do
    tables_healthy = Enum.all?(@tables, fn table ->
      :ets.whereis(table) != :undefined
    end)

    if tables_healthy, do: :ok, else: :error
  rescue
    _ -> :error
  end
end
```

## Key Benefits

### Performance
- **O(1) Lookups**: Direct ETS access bypasses GenServer serialization
- **Read Concurrency**: Multiple processes can read simultaneously
- **Memory Efficiency**: ETS manages memory outside process heap

### Reliability
- **OTP Integration**: Full supervision tree support
- **Fault Tolerance**: Process restart recreates tables automatically
- **Health Monitoring**: Built-in health checks for table availability

### Scalability
- **Large Datasets**: Handle millions of records efficiently
- **Concurrent Access**: No bottleneck on read operations
- **Hot Updates**: Reload data without stopping dependent processes

## Configuration Patterns

### ETS Table Options

```elixir
# Read-heavy workloads
[:set, :named_table, :public, read_concurrency: true]

# Write-heavy workloads
[:set, :named_table, :public, write_concurrency: true]

# Large datasets with memory constraints
[:set, :named_table, :public, compressed: true]

# Duplicate keys needed
[:bag, :named_table, :public, read_concurrency: true]
```

### GenServer State Management

```elixir
# Keep GenServer state minimal
defstruct [
  :table_refs,           # ETS table references
  :metadata_only,        # Don't store actual data here
  :operational_stats,    # Counters and timestamps
  :configuration        # Runtime configuration
]
```

## Common Anti-Patterns

### ❌ Storing Large Data in GenServer State

```elixir
# DON'T: This blocks concurrent access
def handle_call({:get, key}, _from, %{data: data} = state) do
  result = Map.get(data, key)
  {:reply, result, state}
end
```

### ✅ Direct ETS Access

```elixir
# DO: This allows concurrent reads
@spec get(term()) :: {:ok, term()} | {:error, :not_found}
def get(key) do
  case :ets.lookup(@table, key) do
    [{^key, value}] -> {:ok, value}
    [] -> {:error, :not_found}
  end
end
```

### ❌ Unprotected ETS Operations

```elixir
# DON'T: This can crash on missing table
def lookup(key) do
  :ets.lookup(@table, key)
end
```

### ✅ Error-Safe ETS Operations

```elixir
# DO: Handle ArgumentError for missing table
def lookup(key) do
  case :ets.lookup(@table, key) do
    [{^key, value}] -> {:ok, value}
    [] -> {:error, :not_found}
  end
rescue
  ArgumentError -> {:error, :not_found}
end
```

## Testing Strategies

### Unit Testing

```elixir
defmodule MyApp.DataRegistryTest do
  use ExUnit.Case, async: true

  setup do
    # Start registry for each test
    {:ok, pid} = MyApp.DataRegistry.start_link([])
    %{registry: pid}
  end

  test "lookup returns correct data", %{registry: _pid} do
    # Test logic here
  end
end
```

### Integration Testing

```elixir
test "handles table recreation on process restart" do
  {:ok, pid} = MyApp.DataRegistry.start_link([])

  # Populate some data
  :ok = MyApp.DataRegistry.reload()

  # Kill process
  Process.exit(pid, :kill)

  # Verify supervisor restarts with new tables
  assert {:ok, _data} = MyApp.DataRegistry.lookup("test-key")
end
```

### Performance Testing

```elixir
test "concurrent read performance" do
  {:ok, _pid} = MyApp.DataRegistry.start_link([])

  # Spawn multiple readers
  tasks = for i <- 1..100 do
    Task.async(fn ->
      MyApp.DataRegistry.lookup("key-#{i}")
    end)
  end

  # Verify all complete successfully
  results = Task.await_many(tasks)
  assert length(results) == 100
end
```

## Real-World Example

The ResourceRegistry in `apps/prismatic_claude` demonstrates this pattern:

```elixir
# 6 specialized ETS tables for different resource types
@agents_table :prismatic_claude_agents
@commands_table :prismatic_claude_commands
# ... etc

# O(1) lookups across all tables
def lookup(:agent, id), do: ets_lookup(@agents_table, id)
def lookup(:command, id), do: ets_lookup(@commands_table, id)

# Concurrent search across multiple tables
def search(query, opts) do
  types = Keyword.get(opts, :types, [:agent, :command, :policy])

  types
  |> Task.async_stream(&search_table/1)
  |> Enum.flat_map(fn {:ok, results} -> results end)
end
```

## When to Use

### ✅ Good Fit
- Large datasets (>1000 records)
- Read-heavy workloads
- Concurrent access requirements
- Fast startup time needed
- Memory usage is a concern

### ❌ Poor Fit
- Small datasets (<100 records)
- Write-heavy workloads
- Simple key-value storage
- Distributed data requirements
- Complex transactions needed

## Related Patterns

- **Registry Pattern**: Similar concept using Elixir Registry
- **GenStage Producer**: For streaming data scenarios
- **Agent Pattern**: For simpler state management
- **Supervisor Pattern**: For fault-tolerant process trees

---

**Implementation Reference**: `apps/prismatic_claude/lib/prismatic_claude/resource_registry.ex`
**Performance Benchmarks**: See ResourceRegistry tests
**Related Documentation**: [Dynamic Loading Pattern](dynamic-loading.md)