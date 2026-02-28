# CLAUDE.md - Prismatic Storage Core

## Overview

`prismatic_storage_core` is the foundational component of the Prismatic Storage ecosystem. It defines the core traits, protocols, and behaviors that enable the Rust-inspired trait system for Elixir storage abstraction.

## Purpose

This application provides:

- **Core trait definitions** that all storage adapters must implement
- **Protocol specifications** for consistent behavior across adapters
- **Behavior templates** with default implementations
- **Compile-time verification** system for trait compliance
- **Type safety mechanisms** for generic programming

## Architecture

### Key Components

#### 1. Traits System

The core trait definitions that adapters implement:

- `Storable` - Basic storage operations (get, put, delete)
- `Identifiable` - Key/ID management and validation
- `Queryable` - Query interface for complex data retrieval
- `Streamable` - Streaming operations for large datasets
- `Transactional` - Transaction support for ACID operations
- `Observable` - Event emission and monitoring

#### 2. Associated Types

Type-safe generic programming support:

- `Key` - The type used for identifying stored items
- `Value` - The type of data being stored
- `Query` - The query structure for data retrieval
- `Stream` - The streaming interface type

#### 3. Associated Constants

Adapter-specific configuration:

- `MAX_KEY_SIZE` - Maximum key length for the adapter
- `SUPPORTS_TRANSACTIONS` - Boolean indicating transaction support
- `BATCH_SIZE` - Optimal batch size for bulk operations

### Trait Composition

Multiple traits can be combined seamlessly:

```elixir
defmodule MyAdapter do
  use PrismaticStorageCore.Adapter,
    traits: [Storable, Queryable, Streamable]

  # Implementation automatically validates all required traits
end
```

## Implementation Details

### Default Implementations

The core provides sensible defaults that can be overridden:

```elixir
# Default batch implementation using single operations
defimpl Storable, for: MyAdapter do
  def put_batch(adapter, items) do
    # Default implementation calls put/3 for each item
    # Adapters can override for optimized batch operations
  end
end
```

### Compile-time Verification

All trait implementations are verified at compile time:

```elixir
# This will fail compilation if Storable is not properly implemented
defmodule IncompleteAdapter do
  use PrismaticStorageCore.Adapter,
    traits: [Storable]  # Missing required functions will cause compile error
end
```

## Dependencies

- **Elixir**: 1.19+
- **OTP**: 25+

No external dependencies - this is intentionally kept minimal to avoid introducing complexity into the core abstraction layer.

## Usage Examples

### Defining a New Trait

```elixir
defmodule PrismaticStorageCore.Traits.Cacheable do
  @type cache_policy :: :lru | :lfu | :fifo | :random

  @callback set_ttl(adapter :: term(), key :: term(), ttl :: non_neg_integer()) ::
    :ok | {:error, term()}

  @callback get_ttl(adapter :: term(), key :: term()) ::
    {:ok, non_neg_integer()} | {:error, term()}

  @callback cache_policy() :: cache_policy()

  # Default implementation
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticStorageCore.Traits.Cacheable

      def cache_policy(), do: :lru

      defoverridable cache_policy: 0
    end
  end
end
```

### Implementing Core Traits

```elixir
defmodule MyStorageAdapter do
  use PrismaticStorageCore.Adapter,
    traits: [Storable, Identifiable]

  # Required Storable implementations
  def get(adapter, key), do: # implementation
  def put(adapter, key, value), do: # implementation
  def delete(adapter, key), do: # implementation

  # Required Identifiable implementations
  def validate_key(key), do: # implementation
  def normalize_key(key), do: # implementation
end
```

## Testing

### Contract Testing

The core provides contract tests that all adapters must pass:

```elixir
defmodule MyAdapterTest do
  use ExUnit.Case
  use PrismaticStorageCore.ContractTest,
    adapter_module: MyAdapter,
    traits: [Storable, Queryable]
end
```

### Property-Based Testing

Built-in property generators for comprehensive testing:

```elixir
defmodule MyAdapterPropertyTest do
  use ExUnit.Case
  use PropCheck
  use PrismaticStorageCore.PropertyTest

  property "storable operations maintain consistency" do
    forall {key, value} <- {key_generator(), value_generator()} do
      # Property implementation using generated data
    end
  end
end
```

## Performance Characteristics

- **Zero runtime overhead** for trait dispatch (compile-time resolution)
- **Minimal memory footprint** (no runtime trait objects)
- **Efficient protocol dispatch** using Elixir's native protocol system
- **Lazy loading** of trait implementations

## Development Guidelines

### Adding New Traits

1. Define the trait behavior in `lib/traits/`
2. Add comprehensive documentation with examples
3. Implement default behaviors where sensible
4. Add contract tests for the trait
5. Update the main trait composition system

### Trait Design Principles

- **Minimal interface** - Only essential functions in each trait
- **Composable** - Traits should work well together
- **Documentable** - Clear docs with executable examples
- **Testable** - Comprehensive contract and property tests
- **Backwards compatible** - Additive changes only

## Monitoring and Telemetry

### Telemetry Events

The core emits telemetry events for monitoring:

- `[:prismatic_storage_core, :trait, :implementation_loaded]`
- `[:prismatic_storage_core, :adapter, :verified]`
- `[:prismatic_storage_core, :contract_test, :executed]`

### Health Checks

Core system health monitoring:

```elixir
PrismaticStorageCore.Health.check_trait_system()
PrismaticStorageCore.Health.list_loaded_adapters()
PrismaticStorageCore.Health.verify_adapter_contracts()
```

## Links

- **[Main Project Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Storage API Documentation](../prismatic/CLAUDE.md)** - High-level API usage
- **[ETS Adapter Documentation](../prismatic_storage_ets/CLAUDE.md)** - Reference implementation

## Future Enhancements

### Planned Features

- **Trait inheritance** - Allow traits to extend other traits
- **Generic constraints** - More sophisticated type bounds
- **Async traits** - Support for async/await patterns
- **Macro improvements** - Better compile-time error messages
- **IDE integration** - Better tooling support for trait development

### Research Areas

- **Performance optimization** - Further reduction of dispatch overhead
- **Type system integration** - Deeper integration with Elixir's type system
- **Cross-language traits** - Interop with other BEAM languages

---

_This documentation describes the core foundation of Prismatic Storage's trait system and is maintained as part of the overall project documentation._

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
