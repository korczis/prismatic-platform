+++
title = "Storage Adapter Development Prompt"
description = "Platform prompt from .claude/prompts"
weight = 100

[extra]
category = "development"
prompt_type = "system"
tags = ["elixir"]
source = ".claude/prompts"
source_file = ".claude/prompts/storage-adapter-development.md"
provider = "any"
variables = ["company_name", "compliance_standard", "czech_entity_ico", "include_tests", "ip_address", "language", "module_name", "namespace", "person_name", "time_range"]
complexity = "advanced"
stability = "stable"
token_estimate = 5131
use_cases = ["Code generation", "Development scaffolding", "Compliance verification", "Elixir module generation", "Test pattern reference"]
related_prompts = ["real-time-dashboard-development", "development-workflow", "prismatic-storage-analysis", "reactor-prompt", "code-prompt"]
output_type = "object"
output_properties = {"code": "string", "documentation": "string", "dependencies": "array", "tests": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Context

You are developing storage adapters for the Prismatic Storage platform - a Rust-inspired trait-based
storage abstraction system that provides unified APIs across multiple storage backends with
compile-time safety verification and enterprise-grade performance.

## Architecture Overview

### Trait System Foundation

The Prismatic Storage platform uses a sophisticated trait system inspired by Rust, providing:

- **Compile-time verification** of adapter implementations
- **Associated types and constants** for type-safe programming
- **Default implementations** with override capabilities
- **Trait composition** for complex adapter behaviors

### Supported Storage Backends

- **ETS**: High-performance in-memory storage (>100K ops/sec)
- **PostgreSQL/Ecto**: ACID-compliant relational storage
- **Meilisearch**: Full-text search with typo tolerance
- **KuzuDB**: Graph database for relationship analysis
- **Redis**: Distributed caching and pub/sub

## Development Guidelines

### 1. Core Trait Implementation

#### Basic Storable Trait

```elixir
defmodule PrismaticStorage.MyAdapter do
  @moduledoc """
  Custom storage adapter implementing the Prismatic Storage trait system.
  """

  use PrismaticStorageCore.Adapter,
    traits: [Storable, Queryable, Streamable],
    config: %{
      name: :my_adapter,
      backend: :custom,
      capabilities: [:put, :get, :delete, :stream]
    }

  @behaviour PrismaticStorageCore.Storable
  @behaviour PrismaticStorageCore.Queryable
  @behaviour PrismaticStorageCore.Streamable

  # Associated types for compile-time verification
  @type key :: String.t()
  @type value :: term()
  @type options :: keyword()

  # Associated constants
  @max_key_size 1024
  @max_value_size 10_485_760  # 10MB
  @default_timeout 5_000

  # Required Storable implementations
  @impl PrismaticStorageCore.Storable
  def put(key, value, opts \\ []) when is_binary(key) do
    with :ok <- validate_key_size(key),
         :ok <- validate_value_size(value),
         {:ok, stored_value} <- store_value(key, value, opts) do
      # Emit telemetry for monitoring
      emit_telemetry([:put, :success], %{key: key, size: byte_size(value)})
      {:ok, stored_value}
    else
      {:error, reason} = error ->
        emit_telemetry([:put, :error], %{key: key, reason: reason})
        error
    end
  end

  @impl PrismaticStorageCore.Storable
  def get(key, opts \\ []) when is_binary(key) do
    start_time = System.monotonic_time()

    result = case retrieve_value(key, opts) do
      {:ok, value} ->
        emit_telemetry([:get, :success], %{
          key: key,
          duration: System.monotonic_time() - start_time
        })
        {:ok, value}

      {:error, :not_found} = error ->
        emit_telemetry([:get, :miss], %{key: key})
        error

      {:error, reason} = error ->
        emit_telemetry([:get, :error], %{key: key, reason: reason})
        error
    end

    result
  end

  @impl PrismaticStorageCore.Storable
  def delete(key, opts \\ []) when is_binary(key) do
    case remove_value(key, opts) do
      :ok ->
        emit_telemetry([:delete, :success], %{key: key})
        :ok

      {:error, reason} = error ->
        emit_telemetry([:delete, :error], %{key: key, reason: reason})
        error
    end
  end

  # Queryable trait implementation
  @impl PrismaticStorageCore.Queryable
  def query(query_spec, opts \\ []) do
    with {:ok, parsed_query} <- parse_query(query_spec),
         {:ok, results} <- execute_query(parsed_query, opts) do
      emit_telemetry([:query, :success], %{
        query_type: parsed_query.type,
        result_count: length(results)
      })
      {:ok, results}
    end
  end

  # Streamable trait implementation
  @impl PrismaticStorageCore.Streamable
  def stream(query_spec, opts \\ []) do
    Stream.resource(
      fn -> initialize_stream(query_spec, opts) end,
      fn state -> fetch_next_batch(state, opts) end,
      fn state -> cleanup_stream(state) end
    )
  end
end
```

#### Advanced Trait Composition

```elixir
defmodule PrismaticStorage.AdvancedAdapter do
  @moduledoc """
  Advanced adapter demonstrating complex trait composition.
  """

  use PrismaticStorageCore.Adapter,
    traits: [
      Storable,
      Queryable,
      Streamable,
      Transactional,
      Replicable,
      Cacheable
    ]

  # Multi-trait implementations with trait bounds
  def transactional_query(query, transaction_opts \\ []) do
    with_transaction(transaction_opts, fn ->
      query(query)
    end)
  end

  def cached_get(key, cache_opts \\ []) do
    cache_key = build_cache_key(key, cache_opts)

    case get_from_cache(cache_key) do
      {:ok, value} ->
        emit_telemetry([:cache, :hit], %{key: key})
        {:ok, value}

      {:error, :not_found} ->
        case get(key) do
          {:ok, value} = result ->
            put_in_cache(cache_key, value, cache_opts)
            emit_telemetry([:cache, :miss], %{key: key})
            result

          error ->
            error
        end
    end
  end

  # Replication support
  def replicated_put(key, value, replication_opts \\ []) do
    primary_result = put(key, value)

    # Async replication to secondary nodes
    if replication_opts[:async_replication] do
      Task.async(fn ->
        replicate_to_secondaries(key, value, replication_opts)
      end)
    end

    primary_result
  end
end
```

### 2. Performance Optimization

#### Concurrent Operations

```elixir
defmodule PrismaticStorage.PerformanceAdapter do
  @moduledoc """
  High-performance adapter with advanced concurrency patterns.
  """

  # Concurrent batch operations
  def batch_put(key_value_pairs, opts \\ []) do
    concurrency = Keyword.get(opts, :concurrency, System.schedulers_online())

    key_value_pairs
    |> Task.async_stream(
      fn {key, value} -> put(key, value, opts) end,
      max_concurrency: concurrency,
      timeout: 30_000
    )
    |> Enum.map(&extract_result/1)
  end

  def batch_get(keys, opts \\ []) do
    keys
    |> Flow.from_enumerable(stages: 4)
    |> Flow.map(fn key -> {key, get(key, opts)} end)
    |> Enum.into(%{})
  end

  # Streaming with backpressure
  def stream_with_backpressure(query, opts \\ []) do
    demand = Keyword.get(opts, :demand, 100)

    GenStage.stream([
      {__MODULE__.Producer, {query, opts}},
      {GenStage.PartitionDispatcher, partitions: 0..3}
    ])
    |> Stream.chunk_every(demand)
  end

  # Memory-efficient large value handling
  def put_large_value(key, value, opts \\ []) when byte_size(value) > @max_value_size do
    # Chunk large values for efficient storage
    chunks = chunk_value(value, opts)

    chunk_results = chunks
    |> Enum.with_index()
    |> Enum.map(fn {chunk, index} ->
      chunk_key = "#{key}:chunk:#{index}"
      put(chunk_key, chunk, opts)
    end)

    # Store metadata about chunks
    metadata = %{
      chunk_count: length(chunks),
      total_size: byte_size(value),
      content_type: Keyword.get(opts, :content_type)
    }

    with :ok <- Enum.all?(chunk_results, &match?({:ok, _}, &1)),
         {:ok, _} <- put("#{key}:metadata", metadata, opts) do
      {:ok, :chunked}
    end
  end

  def get_large_value(key, opts \\ []) do
    case get("#{key}:metadata", opts) do
      {:ok, metadata} ->
        # Reconstruct from chunks
        chunks = 0..(metadata.chunk_count - 1)
        |> Enum.map(fn index ->
          chunk_key = "#{key}:chunk:#{index}"
          {:ok, chunk} = get(chunk_key, opts)
          chunk
        end)

        reconstructed_value = IO.iodata_to_binary(chunks)
        {:ok, reconstructed_value}

      {:error, :not_found} ->
        # Try regular get for backwards compatibility
        get(key, opts)
    end
  end
end
```

### 3. Telemetry Integration

#### Comprehensive Monitoring

```elixir
defmodule PrismaticStorage.TelemetryAdapter do
  @moduledoc """
  Adapter with comprehensive telemetry and monitoring integration.
  """

  # Detailed telemetry emission
  defp emit_telemetry(event, measurements \\ %{}, metadata \\ %{}) do
    full_event = [:prismatic_storage, :adapter, __MODULE__] ++ event

    enriched_metadata = metadata
    |> Map.put(:adapter, __MODULE__)
    |> Map.put(:timestamp, System.system_time(:microsecond))

    :telemetry.execute(full_event, measurements, enriched_metadata)
  end

  # Performance tracking
  defp with_telemetry_timing(operation, metadata, fun) do
    start_time = System.monotonic_time()

    try do
      result = fun.()

      duration = System.monotonic_time() - start_time
      emit_telemetry([operation, :stop], %{duration: duration}, metadata)

      result
    rescue
      error ->
        duration = System.monotonic_time() - start_time
        emit_telemetry([operation, :exception], %{duration: duration},
          Map.put(metadata, :error, error))
        reraise error, __STACKTRACE__
    end
  end

  # Health check implementation
  def health_check(opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)

    health_checks = [
      check_connectivity(),
      check_performance(),
      check_storage_capacity(),
      check_replication_status()
    ]

    case run_health_checks(health_checks, timeout) do
      {:ok, results} ->
        emit_telemetry([:health_check, :success], %{}, %{results: results})
        {:ok, %{status: :healthy, details: results}}

      {:error, failures} ->
        emit_telemetry([:health_check, :failure], %{}, %{failures: failures})
        {:error, %{status: :unhealthy, failures: failures}}
    end
  end

  defp check_performance do
    # Performance benchmark
    test_key = "health_check:#{System.unique_integer()}"
    test_value = "performance_test_data"

    start_time = System.monotonic_time()

    with {:ok, _} <- put(test_key, test_value),
         {:ok, ^test_value} <- get(test_key),
         :ok <- delete(test_key) do

      duration = System.monotonic_time() - start_time
      duration_ms = System.convert_time_unit(duration, :native, :millisecond)

      if duration_ms < 100 do
        {:ok, %{check: :performance, status: :good, latency_ms: duration_ms}}
      else
        {:warning, %{check: :performance, status: :slow, latency_ms: duration_ms}}
      end
    end
  end
end
```

### 4. Error Handling and Resilience

#### Robust Error Management

```elixir
defmodule PrismaticStorage.ResilientAdapter do
  @moduledoc """
  Adapter with comprehensive error handling and resilience patterns.
  """

  # Retry logic with exponential backoff
  def resilient_put(key, value, opts \\ []) do
    max_retries = Keyword.get(opts, :max_retries, 3)
    initial_delay = Keyword.get(opts, :initial_delay, 100)

    retry_with_backoff(max_retries, initial_delay, fn ->
      put(key, value, opts)
    end)
  end

  defp retry_with_backoff(0, _delay, fun), do: fun.()
  defp retry_with_backoff(retries, delay, fun) do
    case fun.() do
      {:ok, result} -> {:ok, result}
      {:error, reason} when reason in [:timeout, :connection_error] ->
        :timer.sleep(delay)
        retry_with_backoff(retries - 1, delay * 2, fun)
      {:error, _reason} = error -> error
    end
  end

  # Circuit breaker pattern
  defmodule CircuitBreaker do
    use GenServer

    @failure_threshold 5
    @recovery_timeout 30_000

    def start_link(opts) do
      GenServer.start_link(__MODULE__, opts, name: __MODULE__)
    end

    def call(operation) do
      GenServer.call(__MODULE__, {:execute, operation})
    end

    def init(_opts) do
      {:ok, %{
        state: :closed,
        failure_count: 0,
        last_failure_time: nil
      }}
    end

    def handle_call({:execute, operation}, _from, state) do
      case state.state do
        :closed ->
          execute_operation(operation, state)

        :open ->
          if can_attempt_recovery?(state) do
            execute_operation(operation, %{state | state: :half_open})
          else
            {:reply, {:error, :circuit_open}, state}
          end

        :half_open ->
          execute_operation(operation, state)
      end
    end

    defp execute_operation(operation, state) do
      case operation.() do
        {:ok, result} ->
          new_state = %{state | state: :closed, failure_count: 0}
          {:reply, {:ok, result}, new_state}

        {:error, _reason} = error ->
          failure_count = state.failure_count + 1

          new_state = if failure_count >= @failure_threshold do
            %{state |
              state: :open,
              failure_count: failure_count,
              last_failure_time: System.system_time(:millisecond)
            }
          else
            %{state | failure_count: failure_count}
          end

          {:reply, error, new_state}
      end
    end

    defp can_attempt_recovery?(state) do
      System.system_time(:millisecond) - state.last_failure_time > @recovery_timeout
    end
  end
end
```

### 5. Contract Testing

#### Comprehensive Test Suite

```elixir
defmodule PrismaticStorage.AdapterContractTest do
  @moduledoc """
  Behavioral contract testing for storage adapters.
  """

  defmacro __using__(opts) do
    adapter_module = Keyword.fetch!(opts, :adapter_module)
    config = Keyword.get(opts, :config, [])

    quote do
      use ExUnit.Case, async: true
      use PropCheck

      @adapter_module unquote(adapter_module)
      @config unquote(config)

      setup do
        # Initialize adapter for testing
        {:ok, _pid} = @adapter_module.start_link(@config)
        :ok
      end

      describe "basic storage operations" do
        test "put and get round trip" do
          key = "test_key_#{System.unique_integer()}"
          value = "test_value"

          assert {:ok, _} = @adapter_module.put(key, value)
          assert {:ok, ^value} = @adapter_module.get(key)
        end

        test "get non-existent key returns error" do
          non_existent_key = "non_existent_#{System.unique_integer()}"
          assert {:error, :not_found} = @adapter_module.get(non_existent_key)
        end

        test "delete removes key" do
          key = "delete_test_#{System.unique_integer()}"
          value = "delete_value"

          assert {:ok, _} = @adapter_module.put(key, value)
          assert :ok = @adapter_module.delete(key)
          assert {:error, :not_found} = @adapter_module.get(key)
        end
      end

      describe "data integrity" do
        property "storage preserves data integrity" do
          forall {key, value} <- {binary(min_length: 1), term()} do
            {:ok, _} = @adapter_module.put(key, value)
            {:ok, retrieved_value} = @adapter_module.get(key)
            retrieved_value == value
          end
        end

        test "handles large values" do
          key = "large_value_test"
          large_value = String.duplicate("x", 1_000_000)  # 1MB

          assert {:ok, _} = @adapter_module.put(key, large_value)
          assert {:ok, ^large_value} = @adapter_module.get(key)
        end

        test "handles unicode data" do
          key = "unicode_test"
          unicode_value = "🚀 Prismatic Storage with émojis and ñoñó"

          assert {:ok, _} = @adapter_module.put(key, unicode_value)
          assert {:ok, ^unicode_value} = @adapter_module.get(key)
        end
      end

      describe "performance characteristics" do
        test "batch operations complete within timeout" do
          keys_values = 1..100
          |> Enum.map(fn i -> {"batch_key_#{i}", "batch_value_#{i}"} end)

          # Measure batch put performance
          {time_us, results} = :timer.tc(fn ->
            Enum.map(keys_values, fn {key, value} ->
              @adapter_module.put(key, value)
            end)
          end)

          # Should complete within reasonable time (adjust based on adapter)
          assert time_us < 1_000_000  # 1 second
          assert Enum.all?(results, &match?({:ok, _}, &1))
        end

        test "concurrent operations don't interfere" do
          concurrency = 10
          operations_per_task = 50

          tasks = 1..concurrency
          |> Enum.map(fn task_id ->
            Task.async(fn ->
              1..operations_per_task
              |> Enum.map(fn op_id ->
                key = "concurrent_#{task_id}_#{op_id}"
                value = "value_#{task_id}_#{op_id}"

                {:ok, _} = @adapter_module.put(key, value)
                {:ok, ^value} = @adapter_module.get(key)
                :ok = @adapter_module.delete(key)
              end)
            end)
          end)

          # All tasks should complete successfully
          results = Task.await_many(tasks, 30_000)
          assert length(results) == concurrency
        end
      end

      if Code.ensure_loaded?(@adapter_module) and
         function_exported?(@adapter_module, :stream, 2) do
        describe "streaming operations" do
          test "stream returns all stored data" do
            # Setup test data
            test_data = 1..20
            |> Enum.map(fn i -> {"stream_key_#{i}", "stream_value_#{i}"} end)

            # Store test data
            Enum.each(test_data, fn {key, value} ->
              @adapter_module.put(key, value)
            end)

            # Stream and collect results
            streamed_results = @adapter_module.stream({:prefix, "stream_key_"})
            |> Enum.to_list()

            assert length(streamed_results) == 20
          end
        end
      end
    end
  end
end
```

## Performance Benchmarking

### Comprehensive Benchmarks

```elixir
defmodule PrismaticStorage.AdapterBenchmark do
  @moduledoc """
  Performance benchmarking for storage adapters.
  """

  def run_benchmark(adapter_module, config \\ []) do
    {:ok, _pid} = adapter_module.start_link(config)

    Benchee.run(%{
      "put (small)" => fn {key, value} ->
        adapter_module.put(key, value)
      end,
      "put (large)" => fn {key, large_value} ->
        adapter_module.put(key, large_value)
      end,
      "get (hit)" => fn key ->
        adapter_module.get(key)
      end,
      "get (miss)" => fn key ->
        adapter_module.get("nonexistent_#{key}")
      end,
      "delete" => fn key ->
        adapter_module.delete(key)
      end
    },
    inputs: %{
      "small value" => generate_test_data(:small),
      "medium value" => generate_test_data(:medium),
      "large value" => generate_test_data(:large)
    },
    setup: %{
      "small value" => &setup_test_data(&1, :small),
      "medium value" => &setup_test_data(&1, :medium),
      "large value" => &setup_test_data(&1, :large)
    })
  end

  defp generate_test_data(:small) do
    key = "benchmark_key_#{System.unique_integer()}"
    value = String.duplicate("x", 100)  # 100 bytes
    {key, value}
  end

  defp generate_test_data(:medium) do
    key = "benchmark_key_#{System.unique_integer()}"
    value = String.duplicate("x", 10_000)  # 10KB
    {key, value}
  end

  defp generate_test_data(:large) do
    key = "benchmark_key_#{System.unique_integer()}"
    value = String.duplicate("x", 1_000_000)  # 1MB
    {key, value}
  end
end
```

## Success Criteria

### Implementation Quality

- [ ] All required traits implemented with proper error handling
- [ ] Comprehensive test coverage (>95%) with contract testing
- [ ] Performance benchmarks meet target requirements
- [ ] Telemetry integration for monitoring and observability

### Architectural Compliance

- [ ] Follows Rust-inspired trait system patterns
- [ ] Implements unified API contract consistently
- [ ] Supports concurrent operations safely
- [ ] Integrates with existing storage coordination layer

### Production Readiness

- [ ] Health checks implemented and validated
- [ ] Circuit breaker and retry logic for resilience
- [ ] Comprehensive error handling with actionable messages
- [ ] Documentation with examples and usage patterns

This prompt provides comprehensive guidance for developing high-quality storage adapters that
integrate seamlessly with the Prismatic Storage trait system while maintaining excellent
performance, reliability, and maintainability characteristics.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
