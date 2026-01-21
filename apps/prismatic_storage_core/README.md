# Prismatic Storage Core - Foundation Layer

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development



The foundational component of the Prismatic Storage ecosystem that defines the core traits, protocols, and behaviors enabling a Rust-inspired trait system for Elixir storage abstraction.

[![Hex Version](https://img.shields.io/hexpm/v/prismatic_storage_core.svg)](https://hex.pm/packages/prismatic_storage_core)
[![Documentation](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/prismatic_storage_core/)

## Overview

Prismatic Storage Core provides the foundational building blocks for creating unified storage abstractions in Elixir. It implements a Rust-inspired trait system using Elixir behaviors and protocols, enabling compile-time verification of storage adapter implementations.

## Key Features

- **📄 Core Trait Definitions** - Essential traits that all storage adapters implement
- **⚙️ Protocol Specifications** - Consistent behavior contracts across adapters
- **🔍 Compile-time Verification** - Catch missing implementations at compile time
- **🎨 Trait Composition** - Mix multiple traits seamlessly
- **📊 Type Safety** - Associated types for generic programming
- **📝 Default Implementations** - Reduce boilerplate while allowing overrides

## Core Traits

### Storable
Basic storage operations for all adapters:
- `get/3` - Retrieve data by key
- `put/4` - Store data with key
- `delete/3` - Remove data by key
- `put_batch/3` - Efficient batch storage
- `get_batch/3` - Efficient batch retrieval

### Identifiable
Key management and validation:
- `validate_key/1` - Ensure key is valid for adapter
- `normalize_key/1` - Convert key to adapter format
- `key_exists?/2` - Check if key exists

### Queryable
Advanced query capabilities:
- `query/3` - Execute complex queries
- `count/3` - Count matching items
- `exists?/3` - Check if query matches

### Streamable
Streaming operations for large datasets:
- `stream/2` - Create data stream
- `stream_into/3` - Stream data into adapter
- `transform_stream/3` - Transform streaming data

### Transactional
ACID transaction support:
- `transaction/2` - Execute operations in transaction
- `rollback/2` - Roll back transaction
- `commit/2` - Commit transaction

### Observable
Event monitoring and observation:
- `subscribe/3` - Subscribe to storage events
- `emit_event/3` - Emit events to subscribers
- `unsubscribe/2` - Remove event subscription

## Installation

Add `prismatic_storage_core` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_storage_core, "~> 0.1.0"}
  ]
end
```

## Basic Usage

### Implementing a Simple Adapter

```elixir
defmodule MySimpleAdapter do
  use PrismaticStorageCore.Adapter,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable
    ]

  defstruct [:data, :name]

  @impl true
  def new(opts) do
    %__MODULE__{
      data: %{},
      name: Keyword.get(opts, :name, :default)
    }
  end

  # Storable trait implementation
  @impl true
  def get(%__MODULE__{data: data}, key, _opts) do
    case Map.get(data, key) do
      nil -> {:error, :not_found}
      value -> {:ok, value}
    end
  end

  @impl true
  def put(%__MODULE__{data: data} = adapter, key, value, _opts) do
    updated_data = Map.put(data, key, value)
    {:ok, %{adapter | data: updated_data}}
  end

  @impl true
  def delete(%__MODULE__{data: data} = adapter, key, _opts) do
    updated_data = Map.delete(data, key)
    {:ok, %{adapter | data: updated_data}}
  end

  # Identifiable trait implementation
  @impl true
  def validate_key(key) when is_binary(key), do: :ok
  def validate_key(_), do: {:error, :invalid_key}

  @impl true
  def normalize_key(key) when is_atom(key), do: Atom.to_string(key)
  def normalize_key(key) when is_binary(key), do: key
end
```

### Advanced Adapter with Multiple Traits

```elixir
defmodule MyAdvancedAdapter do
  use PrismaticStorageCore.Adapter,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ]

  # Implementation includes all required trait functions
  # Plus query and streaming capabilities
end
```

## Associated Types and Constants

### Associated Types
Provide type safety for generic programming:

```elixir
defmodule MyAdapter do
  use PrismaticStorageCore.Adapter

  @type key_type :: String.t()
  @type value_type :: term()
  @type query_type :: map()

  def associated_types do
    %{
      key: :string,
      value: :term,
      query: :map
    }
  end
end
```

### Associated Constants
Adapter-specific configuration:

```elixir
def associated_constants do
  %{
    max_key_size: 256,
    supports_transactions: true,
    optimal_batch_size: 1000,
    supports_streaming: true
  }
end
```

## Contract Testing

### Basic Contract Tests

```elixir
defmodule MyAdapterTest do
  use ExUnit.Case
  use PrismaticStorageCore.ContractTest,
    adapter_module: MyAdapter,
    traits: [Storable, Identifiable]

  # All trait contracts are automatically tested
end
```

### Custom Contract Tests

```elixir
defmodule MyAdapterCustomTest do
  use ExUnit.Case
  use PrismaticStorageCore.ContractTest

  test "custom adapter behavior" do
    adapter = MyAdapter.new([])

    # Test adapter-specific functionality
    assert {:ok, _} = MyAdapter.put(adapter, "key", "value", [])
    assert {:ok, "value"} = MyAdapter.get(adapter, "key", [])
  end
end
```

## Property-Based Testing

```elixir
defmodule MyAdapterPropertyTest do
  use ExUnit.Case
  use PropCheck
  use PrismaticStorageCore.PropertyTest

  property "storage operations maintain consistency" do
    forall {key, value} <- {key_generator(), value_generator()} do
      adapter = MyAdapter.new([])

      # Property: what you put in, you can get out
      {:ok, updated_adapter} = MyAdapter.put(adapter, key, value, [])
      {:ok, retrieved_value} = MyAdapter.get(updated_adapter, key, [])

      retrieved_value == value
    end
  end
end
```

## Error Handling

### Standard Error Types

```elixir
# Common error returns across all adapters
{:error, :not_found}        # Key not found
{:error, :invalid_key}      # Key format invalid
{:error, :timeout}          # Operation timed out
{:error, :connection_lost}  # Network/connection error
{:error, :permission_denied} # Access denied
{:error, :storage_full}     # Storage capacity exceeded
```

### Custom Error Handling

```elixir
defmodule MyAdapter do
  # Define adapter-specific errors
  defmodule Error do
    defexception [:message, :reason, :adapter]

    def new(reason, adapter) do
      %__MODULE__{
        message: "MyAdapter error: #{inspect(reason)}",
        reason: reason,
        adapter: adapter
      }
    end
  end

  def get(adapter, key, opts) do
    case do_get(adapter, key, opts) do
      {:ok, value} -> {:ok, value}
      {:error, reason} -> {:error, Error.new(reason, adapter)}
    end
  end
end
```

## Performance Considerations

### Zero Runtime Overhead
- Trait dispatch resolved at compile time
- No runtime trait objects or dynamic dispatch
- Minimal memory footprint

### Efficient Protocol Implementation
- Uses Elixir's native protocol system
- Optimized for BEAM virtual machine
- Lazy loading of trait implementations

### Batch Operations
- Default batch implementations using individual operations
- Adapters can override for optimized batch processing
- Automatic batching for streaming operations

## Advanced Features

### Trait Inheritance

```elixir
# Traits can build on other traits
defmodule PrismaticStorageCore.Traits.Advanced do
  use PrismaticStorageCore.Trait,
    requires: [Storable, Queryable]

  @callback advanced_operation(adapter(), term()) :: {:ok, term()} | {:error, term()}
end
```

### Generic Constraints

```elixir
# Type bounds for generic programming
defgeneric migrate_data, bounds: [Streamable, Storable] do
  def migrate_data(source, target, opts) do
    source
    |> stream(opts)
    |> Stream.map(&transform_item/1)
    |> stream_into(target, opts)
  end
end
```

### Async Operations

```elixir
# Support for async/await patterns
defmodule AsyncStorable do
  @callback async_get(adapter(), key(), opts()) :: Task.t()
  @callback async_put(adapter(), key(), value(), opts()) :: Task.t()

  def async_get(adapter, key, opts) do
    Task.async(fn -> adapter.__struct__.get(adapter, key, opts) end)
  end
end
```

## Telemetry and Monitoring

### Core Telemetry Events

```elixir
# Trait system events
[:prismatic_storage_core, :trait, :implementation_loaded]
[:prismatic_storage_core, :adapter, :verified]
[:prismatic_storage_core, :contract_test, :executed]

# Operation events
[:prismatic_storage_core, :operation, :start]
[:prismatic_storage_core, :operation, :stop]
[:prismatic_storage_core, :operation, :exception]
```

### Health Monitoring

```elixir
# System health checks
PrismaticStorageCore.Health.check_trait_system()
PrismaticStorageCore.Health.list_loaded_adapters()
PrismaticStorageCore.Health.verify_adapter_contracts()
```

## Configuration

### Trait Configuration

```elixir
# Configure trait system behavior
config :prismatic_storage_core,
  verify_contracts_at_compile: true,
  enable_telemetry: true,
  strict_type_checking: false
```

### Adapter Configuration

```elixir
# Global adapter defaults
config :prismatic_storage_core, :adapter_defaults,
  timeout: 5000,
  retry_attempts: 3,
  batch_size: 1000
```

## Testing Utilities

### Mock Adapters

```elixir
# Use mock adapters for testing
defmodule TestAdapter do
  use PrismaticStorageCore.MockAdapter,
    traits: [Storable, Identifiable]

  # Automatically implements all traits with in-memory storage
end
```

### Test Helpers

```elixir
defmodule MyTest do
  use ExUnit.Case
  import PrismaticStorageCore.TestHelpers

  test "adapter behavior" do
    adapter = create_test_adapter(MyAdapter, [])

    assert_storage_operation(adapter, :put, ["key", "value", []])
    assert_storage_operation(adapter, :get, ["key", []], "value")
  end
end
```

## Documentation Standards

### Required Documentation
- Every module needs comprehensive `@moduledoc`
- Every public function needs `@doc` with examples
- All functions need `@spec` typespecs
- Include doctests for all examples

### Example Documentation

```elixir
@doc """
Retrieves a value by its key from the adapter.

## Examples

    iex> adapter = MyAdapter.new([])
    iex> {:ok, adapter} = MyAdapter.put(adapter, "key", "value", [])
    iex> MyAdapter.get(adapter, "key", [])
    {:ok, "value"}

    iex> adapter = MyAdapter.new([])
    iex> MyAdapter.get(adapter, "nonexistent", [])
    {:error, :not_found}

"""
@spec get(adapter(), key(), opts()) :: {:ok, value()} | {:error, error()}
def get(adapter, key, opts \\ [])
```

## Contributing

### Development Setup

```bash
cd apps/prismatic_storage_core
mix deps.get
mix test
mix docs
```

### Adding New Traits

1. Create trait behavior in `lib/traits/`
2. Add comprehensive documentation with examples
3. Implement default behaviors where sensible
4. Add contract tests for the trait
5. Update main trait composition system

### Trait Design Principles

- **Minimal interface** - Only essential functions in each trait
- **Composable** - Traits should work well together
- **Documentable** - Clear docs with executable examples
- **Testable** - Comprehensive contract and property tests
- **Backwards compatible** - Additive changes only

## Links

- **[Main Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Storage API Documentation](../prismatic_storage/CLAUDE.md)** - High-level API usage
- **[ETS Adapter Documentation](../prismatic_storage_ets/CLAUDE.md)** - Reference implementation
- **[Ecto Adapter Documentation](../prismatic_storage_ecto/CLAUDE.md)** - Database adapter

## AIAD Integration

This application provides the **foundational trait system** for the AIAD ecosystem's storage layer, enabling consistent adapter implementations.

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **traits-architect** | Trait system design | Domain Expertise |
| **adapter-validator** | Contract testing and validation | Tactical |
| **type-safety-guardian** | Type system enforcement | Specialized |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/test` | Run contract and property tests |
| `/analyze` | Deep code analysis |
| `/refactor` | Safe code refactoring |

### Doctrine Compliance

This application enforces **NO MERCY, NO DOUBTS** doctrine:
- All trait implementations must pass compile-time verification
- Contract tests must achieve 100% coverage
- No trait violations allowed in production adapters

---

## License

This project is licensed under the MIT License - see the [LICENSE](../../LICENSE) file for details.

---

_Prismatic Storage Core provides the foundational abstractions that make the unified storage system possible._

