+++
title = "Prismatic Storage Behaviour Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/behaviour-patterns.md"
provider = "any"
variables = ["compliance_standard", "customization_notes", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 2583
use_cases = ["Code snippet integration", "Reusable component", "Compliance verification", "Elixir module generation", "Test pattern reference"]
related_prompts = ["development-coordination-patterns", "chart-patterns", "tactical-communication-protocols", "typography-ux-patterns", "cross-pollination-matrix"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

Composable patterns for implementing the Prismatic Storage behaviour system, ensuring consistency
across all storage adapters.

## Purpose

Provide standardized patterns for implementing Prismatic Storage behaviours, ensuring compile-time
safety, performance optimization, and consistent behavior across different storage backends.

## Core Behaviour Implementation Pattern

### Basic Adapter Structure

```elixir
defmodule PrismaticStorage.Adapters.MyAdapter do
  use PrismaticStorage.Adapter

  # Required behaviours
  @behaviour PrismaticStorage.Behaviours.Storable
  @behaviour PrismaticStorage.Behaviours.Identifiable

  # Optional behaviours (implement as needed)
  @behaviour PrismaticStorage.Behaviours.Queryable
  @behaviour PrismaticStorage.Behaviours.Streamable
  @behaviour PrismaticStorage.Behaviours.Migratable

  # Adapter metadata
  def adapter_info do
    %{
      name: :my_adapter,
      version: \"1.0.0\",
      capabilities: [:get, :put, :delete, :list],
      performance_class: :high,
      persistence: :ephemeral  # or :persistent
    }
  end

  # Health check implementation
  def health_check(opts \\\\ []) do
    # Implementation specific health checks
  end
end
```

### Storable Behaviour Implementation

```elixir
# Core storage operations
@impl PrismaticStorage.Behaviours.Storable
def get(key, opts \\\\ []) do
  start_time = System.monotonic_time()
  
  :telemetry.execute([:prismatic_storage, :operation, :start], %{}, %{
    adapter: __MODULE__,
    operation: :get,
    key: key
  })
  
  try do
    result = perform_get_operation(key, opts)
    
    :telemetry.execute([:prismatic_storage, :operation, :stop], %{
      duration: System.monotonic_time() - start_time
    }, %{
      adapter: __MODULE__,
      operation: :get,
      result: :success
    })
    
    {:ok, result}
  rescue
    error ->
      :telemetry.execute([:prismatic_storage, :operation, :exception], %{
        duration: System.monotonic_time() - start_time
      }, %{
        adapter: __MODULE__,
        operation: :get,
        error: error
      })
      
      {:error, error}
  end
end

@impl PrismaticStorage.Behaviours.Storable
def put(key, value, opts \\\\ []) do
  # Similar telemetry and error handling pattern
end

@impl PrismaticStorage.Behaviours.Storable
def delete(key, opts \\\\ []) do
  # Similar telemetry and error handling pattern
end
```

### Queryable Behaviour Implementation

```elixir
@impl PrismaticStorage.Behaviours.Queryable
def list(filter \\\\ %{}, opts \\\\ []) do
  # Query implementation with pagination support
  limit = Keyword.get(opts, :limit, 100)
  offset = Keyword.get(opts, :offset, 0)
  
  # Implementation specific querying
  perform_query(filter, limit, offset, opts)
end

@impl PrismaticStorage.Behaviours.Queryable
def count(filter \\\\ %{}, opts \\\\ []) do
  # Efficient count implementation
end

@impl PrismaticStorage.Behaviours.Queryable
def query(query_spec, opts \\\\ []) do
  # Advanced query capabilities
end
```

### Streamable Behaviour Implementation

```elixir
@impl PrismaticStorage.Behaviours.Streamable
def stream(filter \\\\ %{}, opts \\\\ []) do
  # Return a stream for large datasets
  Stream.resource(
    fn -> initialize_stream(filter, opts) end,
    fn state -> fetch_next_batch(state) end,
    fn state -> cleanup_stream(state) end
  )
end

@impl PrismaticStorage.Behaviours.Streamable
def stream_sink(opts \\\\ []) do
  # Create a sink for streaming writes
  GenStage.stream([
    {PrismaticStorage.StreamSink, adapter: __MODULE__, opts: opts}
  ])
end
```

## Error Handling Patterns

### Consistent Error Types

```elixir
# Define adapter-specific error types
defmodule PrismaticStorage.Adapters.MyAdapter.Error do
  defexception [:message, :reason, :operation, :key]

  @type t :: %__MODULE__{
    message: String.t(),
    reason: atom(),
    operation: atom(),
    key: any()
  }
end

# Error handling in operations
defp handle_adapter_error(error, operation, key) do
  %PrismaticStorage.Adapters.MyAdapter.Error{
    message: \"Operation #{operation} failed for key #{inspect(key)}\",
    reason: classify_error(error),
    operation: operation,
    key: key
  }
end
```

### Graceful Degradation

```elixir
# Handle connection failures gracefully
defp with_connection(fun) do
  case get_connection() do
    {:ok, conn} ->
      fun.(conn)
    {:error, reason} ->
      Logger.warn(\"Connection failed: #{inspect(reason)}\")
      {:error, :connection_unavailable}
  end
end
```

## Configuration Patterns

### Adapter Configuration

```elixir
# Configuration schema validation
defmodule PrismaticStorage.Adapters.MyAdapter.Config do
  @moduledoc \"Configuration schema for MyAdapter\"
  
  defstruct [
    :host,
    :port,
    :username,
    :password,
    :database,
    pool_size: 10,
    timeout: 5000,
    retry_attempts: 3
  ]
  
  @type t :: %__MODULE__{
    host: String.t(),
    port: integer(),
    username: String.t(),
    password: String.t(),
    database: String.t(),
    pool_size: integer(),
    timeout: integer(),
    retry_attempts: integer()
  }
  
  def validate(config) do
    # Configuration validation logic
  end
end

# Configuration access pattern
def get_config do
  Application.get_env(:prismatic_storage, __MODULE__, [])
  |> struct(PrismaticStorage.Adapters.MyAdapter.Config, &1)
  |> PrismaticStorage.Adapters.MyAdapter.Config.validate()
end
```

## Testing Patterns

### Contract Test Integration

```elixir
defmodule PrismaticStorage.Adapters.MyAdapterTest do
  use PrismaticStorage.AdapterContractTest,
    adapter_module: PrismaticStorage.Adapters.MyAdapter,
    config: [
      # Test-specific configuration
      host: \"localhost\",
      port: 5432,
      database: \"test_db\"
    ]
    
  # Additional adapter-specific tests
  describe \"adapter-specific functionality\" do
    test \"custom feature works correctly\" do
      # Adapter-specific test cases
    end
  end
end
```

### Property-Based Testing

```elixir
defmodule PrismaticStorage.Adapters.MyAdapterPropertyTest do
  use ExUnit.Case
  use PropCheck
  
  property \"round-trip storage consistency\" do
    forall {key, value} <- {storage_key(), storage_value()} do
      adapter = PrismaticStorage.Adapters.MyAdapter
      
      {:ok} = adapter.put(key, value)
      {:ok, retrieved_value} = adapter.get(key)
      
      retrieved_value == value
    end
  end
  
  # Property generators
  defp storage_key, do: oneof([binary(), integer(), atom()])
  defp storage_value, do: term()
end
```

## Performance Patterns

### Connection Pooling

```elixir
defmodule PrismaticStorage.Adapters.MyAdapter.Pool do
  use GenServer
  
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end
  
  def get_connection(timeout \\\\ 5000) do
    GenServer.call(__MODULE__, :get_connection, timeout)
  end
  
  def return_connection(conn) do
    GenServer.cast(__MODULE__, {:return_connection, conn})
  end
  
  # Pool management implementation
end
```

### Batch Operations

```elixir
# Efficient batch operations
@impl PrismaticStorage.Behaviours.Storable
def put_batch(items, opts \\\\ []) when is_list(items) do
  batch_size = Keyword.get(opts, :batch_size, 100)
  
  items
  |> Enum.chunk_every(batch_size)
  |> Enum.map(&perform_batch_put/1)
  |> Enum.reduce({:ok, []}, &merge_batch_results/2)
end
```

## Best Practices

### Behaviour Implementation

1. **Always implement required behaviours**: Storable and Identifiable are mandatory
1. **Use telemetry consistently**: Instrument all operations for monitoring
1. **Handle errors gracefully**: Provide meaningful error messages and recovery
1. **Validate configurations**: Ensure adapter is properly configured
1. **Optimize for adapter strengths**: Leverage specific backend capabilities

### Performance Considerations

1. **Use connection pooling**: Manage database connections efficiently
1. **Implement batching**: Optimize bulk operations
1. **Cache frequently accessed data**: Reduce backend load
1. **Use streaming for large datasets**: Prevent memory exhaustion
1. **Monitor resource usage**: Track memory and CPU consumption

### Testing Requirements

1. **Use contract tests**: Ensure behaviour compliance
1. **Test error conditions**: Verify graceful error handling
1. **Performance testing**: Validate performance requirements
1. **Integration testing**: Test with real backend systems
1. **Property-based testing**: Verify behavioral consistency

## Anti-Patterns

### Avoid These Mistakes

```elixir
# DON'T: Skip telemetry instrumentation
def get(key, _opts) do
  # Missing telemetry events
  perform_get(key)
end

# DON'T: Ignore error handling
def put(key, value, _opts) do
  # No error handling - will crash on failure
  perform_put(key, value)
  :ok
end

# DON'T: Block on slow operations
def list(filter, opts) do
  # Synchronous operation that could timeout
  heavy_query_operation(filter)
end
```

### Correct Implementations

```elixir
# DO: Proper telemetry and error handling
def get(key, opts) do
  :telemetry.execute([:prismatic_storage, :operation, :start], ...)
  
  try do
    result = perform_get(key, opts)
    :telemetry.execute([:prismatic_storage, :operation, :stop], ...)
    {:ok, result}
  rescue
    error ->
      :telemetry.execute([:prismatic_storage, :operation, :exception], ...)
      {:error, handle_adapter_error(error, :get, key)}
  end
end
```

## Integration

These trait patterns integrate with:

- **Telemetry System**: For monitoring and metrics collection
- **Health Check System**: For adapter status monitoring
- **Configuration System**: For environment-specific settings
- **Testing Framework**: For comprehensive validation
- **Web Interface**: For real-time monitoring and management

Use these patterns to ensure consistent, high-quality behaviour implementations across all Prismatic
Storage adapters.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
