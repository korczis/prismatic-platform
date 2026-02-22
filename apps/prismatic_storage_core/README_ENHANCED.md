# 🔧 Prismatic Storage Core - Foundation Traits & Protocols

The foundational layer of the Prismatic Platform, providing Rust-inspired trait systems, protocols, and compile-time safety mechanisms for storage abstraction.

## 🏗️ Architecture Overview

```
Storage Core Components:
├── Trait System
│   ├── Core Traits (Storable, Queryable, Streamable)
│   ├── Trait Composition & Inheritance
│   ├── Associated Types & Constants
│   └── Default Implementations
├── Protocol Layer
│   ├── Adapter Protocol Definitions
│   ├── Behaviour Specifications
│   ├── Contract Validation
│   └── Runtime Dispatching
├── Type System
│   ├── Generic Type Definitions
│   ├── Constraint Specifications
│   ├── Type Safety Guarantees
│   └── Compile-time Verification
└── Infrastructure
    ├── Error Handling & Recovery
    ├── Telemetry & Monitoring
    ├── Configuration Management
    └── Testing Utilities
```

## 🎯 Core Concepts

### Trait System
Inspired by Rust's powerful trait system, providing:

```elixir
# Define storage capability
defmodule MyStorageAdapter do
  use PrismaticStorageCore.Adapter

  # Required trait implementations
  impl Storable do
    def put(adapter, key, value, opts), do: # implementation
    def get(adapter, key, opts), do: # implementation
    def delete(adapter, key, opts), do: # implementation
  end

  # Optional trait implementations
  impl Queryable do
    def query(adapter, query, opts), do: # implementation
  end

  # Associated types and constants
  associated_type :key_type, String.t()
  associated_type :value_type, term()
  associated_constant :supports_transactions, true
end
```

### Protocol-Based Dispatch
```elixir
# Protocols enable polymorphic behavior
defprotocol PrismaticStorageCore.Storable do
  @doc "Store a key-value pair"
  def put(adapter, key, value, opts \\ [])

  @doc "Retrieve a value by key"
  def get(adapter, key, opts \\ [])

  @doc "Delete a key-value pair"
  def delete(adapter, key, opts \\ [])
end

# Automatic dispatch based on adapter type
PrismaticStorageCore.Storable.put(my_adapter, "key", "value")
```

### Compile-time Safety
```elixir
# Trait bounds ensure compile-time compatibility
defgeneric migrate_data, bounds: [Streamable, Storable] do
  def call(from_adapter, to_adapter, query, opts) do
    # This function is guaranteed to work with any adapter
    # that implements both Streamable and Storable traits
    from_adapter
    |> Streamable.stream(query, opts)
    |> Stream.map(&process_item/1)
    |> Storable.put_stream(to_adapter, opts)
  end
end
```

## 📁 Directory Structure

```
lib/prismatic_storage_core/
├── traits/                        # Core trait definitions
│   ├── storable.ex               # Basic storage operations
│   ├── queryable.ex              # Query capabilities
│   ├── streamable.ex             # Streaming operations
│   ├── indexable.ex              # Indexing support
│   ├── transactional.ex          # Transaction support
│   └── cacheable.ex              # Caching behaviors
├── protocols/                     # Protocol definitions
│   ├── adapter_protocol.ex       # Base adapter protocol
│   ├── health_check.ex           # Health monitoring
│   ├── migration.ex              # Data migration
│   └── telemetry.ex              # Metrics collection
├── types/                         # Type definitions
│   ├── key_types.ex              # Key type specifications
│   ├── value_types.ex            # Value type specifications
│   ├── query_types.ex            # Query DSL types
│   └── result_types.ex           # Result and error types
├── utils/                         # Utility modules
│   ├── validation.ex             # Data validation
│   ├── serialization.ex          # Data serialization
│   ├── error_handling.ex         # Error management
│   └── telemetry.ex              # Monitoring utilities
├── testing/                       # Testing utilities
│   ├── contract_tests.ex         # Adapter contract tests
│   ├── property_tests.ex         # Property-based testing
│   └── mock_adapters.ex          # Testing adapters
└── behaviours/                    # Elixir behaviours
    ├── adapter_behaviour.ex       # Adapter specification
    ├── health_behaviour.ex        # Health check specification
    └── migration_behaviour.ex     # Migration specification
```

## 🔧 Core Traits

### Storable Trait
Basic storage operations for key-value pairs:

```elixir
defmodule PrismaticStorageCore.Traits.Storable do
  @doc "Store a key-value pair"
  @callback put(adapter :: term(), key :: term(), value :: term(), opts :: keyword()) ::
              :ok | {:error, term()}

  @doc "Retrieve a value by key"
  @callback get(adapter :: term(), key :: term(), opts :: keyword()) ::
              {:ok, term()} | {:error, :not_found} | {:error, term()}

  @doc "Delete a key-value pair"
  @callback delete(adapter :: term(), key :: term(), opts :: keyword()) ::
              :ok | {:error, term()}

  @doc "Check if a key exists"
  @callback exists?(adapter :: term(), key :: term(), opts :: keyword()) ::
              boolean() | {:error, term()}

  # Default implementations
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticStorageCore.Traits.Storable

      # Default exists? implementation
      def exists?(adapter, key, opts \\ []) do
        case get(adapter, key, opts) do
          {:ok, _value} -> true
          {:error, :not_found} -> false
          {:error, reason} -> {:error, reason}
        end
      end

      defoverridable exists?: 3
    end
  end
end
```

### Queryable Trait
Advanced query capabilities:

```elixir
defmodule PrismaticStorageCore.Traits.Queryable do
  @doc "Execute a query against the storage"
  @callback query(adapter :: term(), query :: term(), opts :: keyword()) ::
              {:ok, [term()]} | {:error, term()}

  @doc "Count items matching a query"
  @callback count(adapter :: term(), query :: term(), opts :: keyword()) ::
              {:ok, non_neg_integer()} | {:error, term()}

  @doc "Execute an aggregation query"
  @callback aggregate(adapter :: term(), query :: term(), aggregation :: term(), opts :: keyword()) ::
              {:ok, term()} | {:error, term()}

  # Query DSL builders
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticStorageCore.Traits.Queryable
      import PrismaticStorageCore.Query

      # Default count implementation
      def count(adapter, query, opts \\ []) do
        case query(adapter, query, opts) do
          {:ok, results} -> {:ok, length(results)}
          {:error, reason} -> {:error, reason}
        end
      end

      defoverridable count: 3
    end
  end
end
```

### Streamable Trait
Streaming operations for large datasets:

```elixir
defmodule PrismaticStorageCore.Traits.Streamable do
  @doc "Create a stream of data from storage"
  @callback stream(adapter :: term(), query :: term(), opts :: keyword()) ::
              Enumerable.t() | {:error, term()}

  @doc "Stream data into storage"
  @callback stream_into(adapter :: term(), stream :: Enumerable.t(), opts :: keyword()) ::
              :ok | {:error, term()}

  @doc "Transform stream with backpressure"
  @callback stream_transform(adapter :: term(), stream :: Enumerable.t(),
                            transform :: function(), opts :: keyword()) ::
              Enumerable.t() | {:error, term()}

  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticStorageCore.Traits.Streamable

      # Default stream_transform implementation
      def stream_transform(_adapter, stream, transform, opts \\ []) do
        stream
        |> Stream.map(transform)
        |> apply_stream_opts(opts)
      end

      defoverridable stream_transform: 4
    end
  end
end
```

## 🔗 Trait Composition

### Multiple Trait Implementation
```elixir
defmodule MyAdvancedAdapter do
  use PrismaticStorageCore.Adapter

  # Implement multiple traits
  impl Storable do
    def put(adapter, key, value, opts), do: # implementation
    def get(adapter, key, opts), do: # implementation
    def delete(adapter, key, opts), do: # implementation
  end

  impl Queryable do
    def query(adapter, query, opts), do: # implementation
  end

  impl Streamable do
    def stream(adapter, query, opts), do: # implementation
    def stream_into(adapter, stream, opts), do: # implementation
  end

  impl Transactional do
    def transaction(adapter, fun, opts), do: # implementation
    def begin_transaction(adapter, opts), do: # implementation
    def commit_transaction(adapter, tx, opts), do: # implementation
    def rollback_transaction(adapter, tx, opts), do: # implementation
  end
end
```

### Trait Bounds and Constraints
```elixir
defmodule PrismaticStorageCore.Operations do
  # Function that requires specific trait implementations
  defgeneric safe_migration, bounds: [Storable, Streamable, Transactional] do
    def call(from_adapter, to_adapter, query, opts) do
      # Guaranteed to have all required capabilities
      Transactional.transaction(to_adapter, fn ->
        from_adapter
        |> Streamable.stream(query, opts)
        |> Stream.chunk_every(1000)
        |> Enum.each(fn batch ->
          Enum.each(batch, fn {key, value} ->
            Storable.put(to_adapter, key, value, opts)
          end)
        end)
      end)
    end
  end
end
```

## 📊 Type System

### Generic Type Definitions
```elixir
defmodule PrismaticStorageCore.Types do
  @type key() :: String.t() | atom() | binary() | term()
  @type value() :: term()
  @type opts() :: keyword()
  @type result(success_type) :: {:ok, success_type} | {:error, term()}

  @type adapter_config() :: %{
    required(:module) => module(),
    required(:config) => term(),
    optional(:health_check_interval) => pos_integer(),
    optional(:max_retries) => non_neg_integer()
  }

  @type query() ::
    {:all} |
    {:filter, term()} |
    {:range, start :: term(), end :: term()} |
    {:custom, term()}
end
```

### Associated Types
```elixir
defmodule MyAdapter do
  use PrismaticStorageCore.Adapter

  # Define adapter-specific types
  associated_type :key_type, String.t()
  associated_type :value_type, Jason.encoded_value()
  associated_type :query_type, map()
  associated_type :config_type, %{host: String.t(), port: pos_integer()}

  # Associated constants
  associated_constant :supports_transactions, true
  associated_constant :supports_secondary_indexes, false
  associated_constant :max_key_size, 1024
  associated_constant :max_value_size, 16_777_216  # 16MB
end
```

## 🧪 Testing Framework

### Contract Testing
Ensure all adapters follow the same behavioral contracts:

```elixir
defmodule MyAdapterTest do
  use ExUnit.Case
  use PrismaticStorageCore.AdapterContractTest,
    adapter_module: MyAdapter,
    config: [host: "localhost", port: 9200]

  # Contract tests automatically verify:
  # - All required trait implementations
  # - Correct return types and error handling
  # - Edge cases and error conditions
  # - Performance characteristics
end
```

### Property-Based Testing
```elixir
defmodule PrismaticStorageCore.PropertyTests do
  use ExUnit.Case
  use PropCheck

  property "put then get returns same value", [:verbose] do
    forall {key, value} <- {key_generator(), value_generator()} do
      adapter = setup_test_adapter()

      :ok = Storable.put(adapter, key, value)
      {:ok, retrieved_value} = Storable.get(adapter, key)

      retrieved_value == value
    end
  end

  property "delete removes key", [:verbose] do
    forall {key, value} <- {key_generator(), value_generator()} do
      adapter = setup_test_adapter()

      :ok = Storable.put(adapter, key, value)
      :ok = Storable.delete(adapter, key)

      Storable.get(adapter, key) == {:error, :not_found}
    end
  end
end
```

### Mock Adapters
```elixir
defmodule PrismaticStorageCore.MockAdapter do
  use PrismaticStorageCore.Adapter

  # Simple in-memory implementation for testing
  impl Storable do
    def put(_adapter, key, value, _opts) do
      :ets.insert(__MODULE__, {key, value})
      :ok
    end

    def get(_adapter, key, _opts) do
      case :ets.lookup(__MODULE__, key) do
        [{^key, value}] -> {:ok, value}
        [] -> {:error, :not_found}
      end
    end

    def delete(_adapter, key, _opts) do
      :ets.delete(__MODULE__, key)
      :ok
    end
  end
end
```

## 📈 Performance & Monitoring

### Telemetry Integration
```elixir
defmodule PrismaticStorageCore.Telemetry do
  # Emit telemetry events for all operations
  def emit_operation_start(adapter, operation, metadata) do
    :telemetry.execute(
      [:prismatic_storage_core, :operation, :start],
      %{system_time: System.system_time()},
      %{adapter: adapter, operation: operation} |> Map.merge(metadata)
    )
  end

  def emit_operation_stop(adapter, operation, duration, metadata) do
    :telemetry.execute(
      [:prismatic_storage_core, :operation, :stop],
      %{duration: duration},
      %{adapter: adapter, operation: operation} |> Map.merge(metadata)
    )
  end
end
```

### Performance Benchmarking
```elixir
defmodule PrismaticStorageCore.Benchmark do
  def benchmark_adapter(adapter_module, config, operations \\ 10_000) do
    adapter = adapter_module.start_link(config)

    # Benchmark basic operations
    put_time = benchmark_put(adapter, operations)
    get_time = benchmark_get(adapter, operations)
    delete_time = benchmark_delete(adapter, operations)

    %{
      operations_per_second: %{
        put: operations / (put_time / 1_000_000),
        get: operations / (get_time / 1_000_000),
        delete: operations / (delete_time / 1_000_000)
      },
      average_latency_microseconds: %{
        put: put_time / operations,
        get: get_time / operations,
        delete: delete_time / operations
      }
    }
  end
end
```

## 🔧 Configuration & Setup

### Adapter Registration
```elixir
# Register adapters with the core system
PrismaticStorageCore.register_adapter(:my_cache, {
  MyAdapter,
  %{host: "localhost", port: 6379}
})

# Verify adapter capabilities
capabilities = PrismaticStorageCore.get_adapter_capabilities(:my_cache)
# %{
#   traits: [:storable, :queryable, :streamable],
#   supports_transactions: false,
#   supports_indexes: true,
#   max_key_size: 1024
# }
```

### Health Monitoring
```elixir
defmodule PrismaticStorageCore.Health do
  def check_adapter(adapter) do
    try do
      # Basic health check operations
      test_key = "health_check_#{System.system_time()}"
      test_value = "ok"

      with :ok <- Storable.put(adapter, test_key, test_value),
           {:ok, ^test_value} <- Storable.get(adapter, test_key),
           :ok <- Storable.delete(adapter, test_key) do
        {:ok, %{status: :healthy, latency: measure_latency(adapter)}}
      else
        error -> {:error, %{status: :unhealthy, reason: error}}
      end
    rescue
      e -> {:error, %{status: :unhealthy, exception: e}}
    end
  end
end
```

## 🚀 Usage Examples

### Basic Adapter Implementation
```elixir
defmodule MySimpleAdapter do
  use PrismaticStorageCore.Adapter

  # Minimal required implementation
  impl Storable do
    def put(adapter, key, value, _opts) do
      GenServer.call(adapter.pid, {:put, key, value})
    end

    def get(adapter, key, _opts) do
      GenServer.call(adapter.pid, {:get, key})
    end

    def delete(adapter, key, _opts) do
      GenServer.call(adapter.pid, {:delete, key})
    end
  end

  # Adapter configuration
  associated_type :key_type, String.t()
  associated_type :value_type, binary()
  associated_constant :supports_transactions, false
end
```

### Advanced Features Usage
```elixir
# Using trait composition for complex operations
defmodule DataMigration do
  def migrate_with_validation(from_adapter, to_adapter, validation_fn) do
    # Requires both adapters to implement Storable and Streamable
    from_adapter
    |> Streamable.stream({:all})
    |> Stream.filter(validation_fn)
    |> Stream.chunk_every(1000)
    |> Enum.each(fn batch ->
      Storable.put_batch(to_adapter, batch)
    end)
  end
end
```

## 📚 API Documentation

### Core Functions
- `PrismaticStorageCore.register_adapter/2` - Register new adapter
- `PrismaticStorageCore.get_adapter/1` - Retrieve adapter instance
- `PrismaticStorageCore.list_adapters/0` - List all registered adapters
- `PrismaticStorageCore.health_check/1` - Check adapter health
- `PrismaticStorageCore.benchmark/2` - Performance benchmarking

### Trait Functions
- `Storable.{put,get,delete,exists?}/3` - Basic storage operations
- `Queryable.{query,count,aggregate}/3` - Query operations
- `Streamable.{stream,stream_into,stream_transform}/3` - Streaming operations
- `Transactional.{transaction,begin_transaction}/3` - Transaction support

## 🔒 Security Considerations

### Data Validation
```elixir
defmodule PrismaticStorageCore.Validation do
  def validate_key(key) when is_binary(key) and byte_size(key) > 0, do: :ok
  def validate_key(_), do: {:error, :invalid_key}

  def validate_value(value) when byte_size(:erlang.term_to_binary(value)) <= @max_value_size do
    :ok
  end
  def validate_value(_), do: {:error, :value_too_large}
end
```

### Access Control
```elixir
defmodule PrismaticStorageCore.AccessControl do
  def authorize_operation(adapter, operation, context) do
    case get_permissions(context) do
      permissions when operation in permissions -> :ok
      _ -> {:error, :unauthorized}
    end
  end
end
```

---

**Built with ❤️ for type-safe, high-performance storage abstraction** 🔧

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
