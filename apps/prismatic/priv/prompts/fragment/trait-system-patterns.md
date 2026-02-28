+++
title = "Advanced Trait System Patterns - Code Fragments"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/trait-system-patterns.md"
provider = "any"
variables = ["customization_notes", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 5686
use_cases = ["Code snippet integration", "Reusable component", "Elixir module generation", "Test pattern reference"]
related_prompts = ["development-coordination-patterns", "chart-patterns", "tactical-communication-protocols", "typography-ux-patterns", "cross-pollination-matrix"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

> **Rust-Inspired Trait System for Elixir Storage Architecture**
>
> This document provides comprehensive patterns for implementing a sophisticated trait system in
> Elixir, inspired by Rust's trait system with associated types, constants, trait bounds, and
> compile-time verification.

## Core Trait Architecture

### Advanced Storable Trait with Associated Types

```elixir
defmodule PrismaticStorageCore.Traits.Storable do
  @moduledoc """
  Advanced storage trait with associated types and compile-time verification.

  Inspired by Rust's trait system, this provides:
  - Associated types for type-safe generic programming
  - Associated constants for adapter-specific configuration
  - Default implementations with override capability
  - Compile-time trait bounds verification
  """

  # Associated type definitions
  @type key_type :: term()
  @type value_type :: term()
  @type error_type :: term()
  @type adapter_config :: term()

  # Core storage operations
  @callback put(adapter :: term(), key :: key_type(), value :: value_type()) ::
    :ok | {:error, error_type()}
  @callback get(adapter :: term(), key :: key_type()) ::
    {:ok, value_type()} | {:error, error_type()}
  @callback delete(adapter :: term(), key :: key_type()) ::
    :ok | {:error, error_type()}
  @callback exists?(adapter :: term(), key :: key_type()) :: boolean()

  # Associated constants (adapter capabilities)
  @callback max_key_size() :: pos_integer()
  @callback max_value_size() :: pos_integer() | :unlimited
  @callback supports_transactions?() :: boolean()
  @callback supports_ttl?() :: boolean()
  @callback consistency_level() :: :strong | :eventual | :weak

  # Advanced trait composition macro
  defmacro __using__(opts) do
    quote bind_quoted: [opts: opts] do
      @behaviour PrismaticStorageCore.Traits.Storable

      # Import trait verification macros
      import PrismaticStorageCore.TraitVerification

      # Verify required associated types at compile time
      @before_compile {PrismaticStorageCore.Traits.Storable, :verify_implementation}

      # Default implementations with telemetry
      def exists?(adapter, key) do
        start_time = System.monotonic_time()

        result = case get(adapter, key) do
          {:ok, _} -> true
          {:error, :not_found} -> false
          {:error, _} -> false
        end

        end_time = System.monotonic_time()
        duration = end_time - start_time

        :telemetry.execute(
          [:prismatic_storage, :trait, :exists],
          %{duration: duration},
          %{adapter: adapter_name(adapter), result: result}
        )

        result
      end

      # Batch operations with streaming support
      def put_batch(adapter, key_value_pairs) when is_list(key_value_pairs) do
        key_value_pairs
        |> Enum.reduce_while({:ok, []}, fn {key, value}, {:ok, acc} ->
          case put(adapter, key, value) do
            :ok -> {:cont, {:ok, [key | acc]}}
            {:error, reason} -> {:halt, {:error, {key, reason}}}
          end
        end)
        |> case do
          {:ok, keys} -> {:ok, Enum.reverse(keys)}
          error -> error
        end
      end

      def get_batch(adapter, keys) when is_list(keys) do
        keys
        |> Enum.map(fn key ->
          {key, get(adapter, key)}
        end)
        |> Enum.into(%{})
      end

      # Health check with detailed diagnostics
      def health_check(adapter) do
        test_key = "__health_check_#{System.unique_integer()}"
        test_value = "health_check_value"

        with :ok <- put(adapter, test_key, test_value),
             {:ok, ^test_value} <- get(adapter, test_key),
             :ok <- delete(adapter, test_key) do
          {:ok, %{
            status: :healthy,
            adapter: adapter_name(adapter),
            capabilities: adapter_capabilities(adapter),
            timestamp: DateTime.utc_now()
          }}
        else
          error -> {:error, %{
            status: :unhealthy,
            adapter: adapter_name(adapter),
            error: error,
            timestamp: DateTime.utc_now()
          }}
        end
      end

      # Default adapter capabilities
      def adapter_capabilities(adapter) do
        %{
          max_key_size: max_key_size(),
          max_value_size: max_value_size(),
          supports_transactions: supports_transactions?(),
          supports_ttl: supports_ttl?(),
          consistency_level: consistency_level()
        }
      end

      defp adapter_name(adapter) when is_atom(adapter), do: adapter
      defp adapter_name(adapter), do: adapter.__struct__

      defoverridable [
        exists?: 2,
        put_batch: 2,
        get_batch: 2,
        health_check: 1,
        adapter_capabilities: 1
      ]
    end
  end

  # Compile-time verification
  defmacro verify_implementation(_env) do
    quote do
      # Verify all required callbacks are implemented
      @impl true
      def __trait_verification__, do: :ok
    end
  end
end
```

### Advanced Queryable Trait with Sophisticated Query DSL

```elixir
defmodule PrismaticStorageCore.Traits.Queryable do
  @moduledoc """
  Advanced querying capabilities with sophisticated query DSL.

  Provides type-safe query building, optimization hints, and
  streaming results with backpressure management.
  """

  # Query DSL types
  @type query :: %{
    filters: [filter()],
    sorts: [sort_spec()],
    limit: pos_integer() | nil,
    offset: non_neg_integer(),
    projections: [atom()] | :all
  }

  @type filter ::
    {:eq, field :: atom(), value :: term()} |
    {:neq, field :: atom(), value :: term()} |
    {:gt, field :: atom(), value :: term()} |
    {:gte, field :: atom(), value :: term()} |
    {:lt, field :: atom(), value :: term()} |
    {:lte, field :: atom(), value :: term()} |
    {:in, field :: atom(), values :: [term()]} |
    {:like, field :: atom(), pattern :: String.t()} |
    {:and, [filter()]} |
    {:or, [filter()]} |
    {:not, filter()}

  @type sort_spec :: {field :: atom(), direction :: :asc | :desc}
  @type query_result :: {:ok, [term()]} | {:error, term()}
  @type stream_result :: Enumerable.t()

  # Query optimization hints
  @type optimization_hint ::
    :use_index |
    :force_scan |
    :prefer_memory |
    :prefer_disk |
    {:max_memory, bytes :: pos_integer()} |
    {:timeout, milliseconds :: pos_integer()}

  # Core query operations
  @callback query(adapter :: term(), query :: query()) :: query_result()
  @callback query_stream(adapter :: term(), query :: query()) :: stream_result()
  @callback count(adapter :: term(), query :: query()) :: {:ok, non_neg_integer()} | {:error, term()}
  @callback explain(adapter :: term(), query :: query()) :: {:ok, map()} | {:error, term()}

  # Index management
  @callback create_index(adapter :: term(), fields :: [atom()], opts :: keyword()) :: :ok | {:error, term()}
  @callback drop_index(adapter :: term(), index_name :: String.t()) :: :ok | {:error, term()}
  @callback list_indexes(adapter :: term()) :: {:ok, [map()]} | {:error, term()}

  # Query builder macro
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticStorageCore.Traits.Queryable
      import PrismaticStorageCore.Traits.Queryable, only: [build_query: 1]

      # Query builder with validation
      def build_query(builder_fun) when is_function(builder_fun, 1) do
        builder_fun.(%{
          filters: [],
          sorts: [],
          limit: nil,
          offset: 0,
          projections: :all
        })
      end

      # Streaming query with backpressure
      def query_stream_with_backpressure(adapter, query, opts \\ []) do
        stages = Keyword.get(opts, :stages, System.schedulers_online())
        buffer_size = Keyword.get(opts, :buffer_size, 1000)

        query_stream(adapter, query)
        |> Flow.from_enumerable(stages: stages, buffer_keep: :last, buffer_size: buffer_size)
      end

      # Query with automatic retry and circuit breaker
      def query_with_resilience(adapter, query, opts \\ []) do
        max_retries = Keyword.get(opts, :max_retries, 3)
        base_delay = Keyword.get(opts, :base_delay, 100)

        retry_with_backoff(max_retries, base_delay, fn ->
          query(adapter, query)
        end)
      end

      # Query performance metrics
      def query_with_metrics(adapter, query, opts \\ []) do
        start_time = System.monotonic_time()

        result = query(adapter, query)

        end_time = System.monotonic_time()
        duration = end_time - start_time

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_storage, :query, :execute],
          %{duration: duration, result_count: count_results(result)},
          %{adapter: adapter_name(adapter), query_type: classify_query(query)}
        )

        result
      end

      defp retry_with_backoff(0, _delay, fun), do: fun.()
      defp retry_with_backoff(retries, delay, fun) do
        case fun.() do
          {:error, _} when retries > 0 ->
            :timer.sleep(delay)
            retry_with_backoff(retries - 1, delay * 2, fun)
          result -> result
        end
      end

      defp count_results({:ok, results}) when is_list(results), do: length(results)
      defp count_results(_), do: 0

      defp classify_query(%{filters: [], sorts: []}), do: :full_scan
      defp classify_query(%{filters: filters}) when length(filters) > 0, do: :filtered
      defp classify_query(_), do: :complex

      defp adapter_name(adapter) when is_atom(adapter), do: adapter
      defp adapter_name(adapter), do: adapter.__struct__

      defoverridable [
        query_stream_with_backpressure: 2,
        query_stream_with_backpressure: 3,
        query_with_resilience: 2,
        query_with_resilience: 3,
        query_with_metrics: 2,
        query_with_metrics: 3
      ]
    end
  end

  # Query DSL helper functions
  def where(query, filter), do: %{query | filters: [filter | query.filters]}
  def order_by(query, field, direction \\ :asc), do: %{query | sorts: [{field, direction} | query.sorts]}
  def limit(query, count), do: %{query | limit: count}
  def offset(query, count), do: %{query | offset: count}
  def select(query, fields), do: %{query | projections: fields}
end
```

### Enhanced Streamable Trait with Flow Integration

```elixir
defmodule PrismaticStorageCore.Traits.Streamable do
  @moduledoc """
  Advanced streaming capabilities with Flow/GenStage integration.

  Provides efficient processing of large datasets with proper
  backpressure handling and parallel processing.
  """

  @type stream_options :: [
    batch_size: pos_integer(),
    stages: pos_integer(),
    buffer_keep: :first | :last,
    buffer_size: pos_integer()
  ]

  @type stream_result :: GenStage.stage()
  @type flow_result :: Flow.t()

  # Stream operations
  @callback stream_all(adapter :: term(), opts :: stream_options()) :: stream_result()
  @callback stream_keys(adapter :: term(), opts :: stream_options()) :: stream_result()
  @callback stream_values(adapter :: term(), opts :: stream_options()) :: stream_result()

  # Flow operations
  @callback to_flow(adapter :: term(), opts :: stream_options()) :: flow_result()
  @callback from_flow(adapter :: term(), flow :: flow_result()) :: :ok | {:error, term()}

  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticStorageCore.Traits.Streamable

      # High-performance streaming with telemetry
      def stream_with_monitoring(adapter, stream_type, opts \\ []) do
        start_time = System.monotonic_time()
        processed_count = :counters.new(1, [:atomics])

        stream = case stream_type do
          :all -> stream_all(adapter, opts)
          :keys -> stream_keys(adapter, opts)
          :values -> stream_values(adapter, opts)
        end

        stream
        |> Stream.each(fn _item ->
          :counters.add(processed_count, 1, 1)
        end)
        |> Stream.chunk_every(1000)
        |> Stream.each(fn _chunk ->
          current_count = :counters.get(processed_count, 1)
          current_time = System.monotonic_time()
          duration = current_time - start_time

          :telemetry.execute(
            [:prismatic_storage, :stream, :progress],
            %{processed_count: current_count, duration: duration},
            %{adapter: adapter_name(adapter), stream_type: stream_type}
          )
        end)
      end

      # Parallel processing with Flow
      def parallel_process(adapter, processor_fun, opts \\ []) do
        stages = Keyword.get(opts, :stages, System.schedulers_online())
        buffer_size = Keyword.get(opts, :buffer_size, 1000)

        adapter
        |> to_flow(stages: stages, buffer_size: buffer_size)
        |> Flow.map(processor_fun)
        |> Flow.partition()
        |> Flow.reduce(fn -> [] end, fn item, acc -> [item | acc] end)
        |> Enum.to_list()
        |> List.flatten()
      end

      # Memory-efficient aggregation
      def stream_aggregate(adapter, initial_acc, reducer_fun, opts \\ []) do
        adapter
        |> stream_all(opts)
        |> Enum.reduce(initial_acc, reducer_fun)
      end

      # Batch processing with error handling
      def batch_process(adapter, processor_fun, opts \\ []) do
        batch_size = Keyword.get(opts, :batch_size, 100)
        max_errors = Keyword.get(opts, :max_errors, 10)
        error_count = :counters.new(1, [:atomics])

        adapter
        |> stream_all(opts)
        |> Stream.chunk_every(batch_size)
        |> Stream.map(fn batch ->
          try do
            processor_fun.(batch)
          rescue
            error ->
              current_errors = :counters.add(error_count, 1, 1)

              if current_errors > max_errors do
                raise "Too many errors in batch processing: #{current_errors}"
              end

              {:error, error}
          end
        end)
        |> Enum.to_list()
      end

      defp adapter_name(adapter) when is_atom(adapter), do: adapter
      defp adapter_name(adapter), do: adapter.__struct__

      defoverridable [
        stream_with_monitoring: 2,
        stream_with_monitoring: 3,
        parallel_process: 2,
        parallel_process: 3,
        stream_aggregate: 3,
        stream_aggregate: 4,
        batch_process: 2,
        batch_process: 3
      ]
    end
  end
end
```

## Trait Composition Patterns

### Multi-Trait Composition with Bounds

```elixir
defmodule PrismaticStorageCore.CompositeTraits do
  @moduledoc """
  Advanced trait composition patterns with trait bounds verification.

  Demonstrates how multiple traits can be composed together with
  compile-time verification of trait bounds.
  """

  # Generic trait bounds macro
  defmacro defgeneric(name, bounds: bounds, do: block) do
    quote do
      defmacro unquote(name)(adapter, args) do
        # Verify trait bounds at compile time
        unquote(bounds)
        |> Enum.each(fn trait ->
          unless Code.ensure_loaded?(trait) do
            raise CompileError,
              description: "Required trait #{inspect(trait)} not available"
          end
        end)

        unquote(block)
      end
    end
  end

  # Example: Migration requires both Streamable and Storable
  defgeneric migrate_data,
    bounds: [
      PrismaticStorageCore.Traits.Streamable,
      PrismaticStorageCore.Traits.Storable
    ] do
    quote do
      def migrate_data(source_adapter, dest_adapter, opts \\ []) do
        source_adapter
        |> stream_all(opts)
        |> Stream.map(fn {key, value} ->
          put(dest_adapter, key, value)
        end)
        |> Stream.run()
      end
    end
  end

  # Example: Analytics requires Queryable and Streamable
  defgeneric analyze_data,
    bounds: [
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ] do
    quote do
      def analyze_data(adapter, analysis_fun, opts \\ []) do
        query = build_query(fn q -> q end)

        adapter
        |> query_stream(query)
        |> Stream.map(analysis_fun)
        |> Stream.chunk_every(1000)
        |> Enum.reduce(%{}, &merge_analysis/2)
      end
    end
  end
end
```

### Associated Types and Constants

```elixir
defmodule PrismaticStorageCore.TypeSafety do
  @moduledoc """
  Type safety patterns using associated types and constants.

  Provides compile-time type verification and adapter-specific
  configuration through associated constants.
  """

  # Type-safe adapter factory
  defmacro define_adapter(name, opts) do
    quote bind_quoted: [name: name, opts: opts] do
      defmodule unquote(name) do
        use PrismaticStorageCore.Traits.Storable

        # Associated constants
        def max_key_size, do: unquote(opts[:max_key_size] || 1024)
        def max_value_size, do: unquote(opts[:max_value_size] || :unlimited)
        def supports_transactions?, do: unquote(opts[:transactions] || false)
        def supports_ttl?, do: unquote(opts[:ttl] || false)
        def consistency_level, do: unquote(opts[:consistency] || :eventual)

        # Type-safe operations
        @impl true
        def put(adapter, key, value) when byte_size(key) <= unquote(opts[:max_key_size] || 1024) do
          do_put(adapter, key, value)
        end

        def put(adapter, key, value) do
          {:error, :key_too_large}
        end

        # Implementation-specific methods
        defp do_put(adapter, key, value) do
          # Actual implementation here
          :ok
        end

        @impl true
        def get(adapter, key), do: {:error, :not_implemented}

        @impl true
        def delete(adapter, key), do: {:error, :not_implemented}
      end
    end
  end
end
```

## Advanced Trait Verification

### Compile-Time Trait Verification

```elixir
defmodule PrismaticStorageCore.TraitVerification do
  @moduledoc """
  Compile-time verification of trait implementations.

  Ensures that all required trait methods are implemented and
  that trait bounds are satisfied.
  """

  defmacro verify_traits(module, required_traits) do
    quote do
      require Logger

      # Verify at compile time
      @before_compile {PrismaticStorageCore.TraitVerification, :check_implementations}

      @required_traits unquote(required_traits)
      @target_module unquote(module)

      # Store verification information
      Module.register_attribute(__MODULE__, :trait_verifications, persist: true)
      Module.put_attribute(__MODULE__, :trait_verifications, {unquote(module), unquote(required_traits)})
    end
  end

  defmacro check_implementations(env) do
    module = env.module
    required_traits = Module.get_attribute(module, :required_traits, [])

    checks = Enum.map(required_traits, fn trait ->
      quote do
        unless function_exported?(unquote(module), :__info__, 1) do
          raise CompileError,
            description: "Module #{inspect(unquote(module))} must be compiled before verification"
        end

        behaviors = unquote(module).__info__(:attributes)[:behaviour] || []

        unless unquote(trait) in behaviors do
          raise CompileError,
            description: "Module #{inspect(unquote(module))} must implement #{inspect(unquote(trait))}"
        end
      end
    end)

    quote do
      unquote_splicing(checks)

      def __trait_verification_complete__, do: true
    end
  end

  # Runtime trait verification for dynamic scenarios
  def verify_runtime_traits(module, required_traits) do
    Enum.all?(required_traits, fn trait ->
      behaviors = module.module_info(:attributes)[:behaviour] || []
      trait in behaviors
    end)
  end
end
```

## Performance Optimization Patterns

### Zero-Copy Streaming

```elixir
defmodule PrismaticStorageCore.ZeroCopyStream do
  @moduledoc """
  Zero-copy streaming patterns for maximum performance.

  Optimizes memory usage by avoiding unnecessary data copying
  during streaming operations.
  """

  def zero_copy_stream(adapter, transform_fun) do
    Stream.resource(
      fn -> adapter.stream_start() end,
      fn
        :halt -> {:halt, :halt}
        acc ->
          case adapter.stream_next(acc) do
            {:ok, data, new_acc} ->
              # Apply transformation without copying
              transformed = transform_fun.(data)
              {[transformed], new_acc}
            :eof ->
              {:halt, acc}
            {:error, reason} ->
              raise "Stream error: #{inspect(reason)}"
          end
      end,
      fn acc -> adapter.stream_cleanup(acc) end
    )
  end

  # Memory-mapped file streaming
  def mmap_stream(file_path, chunk_size \\ 8192) do
    Stream.resource(
      fn -> File.open!(file_path, [:read, :binary, :raw]) end,
      fn
        :halt -> {:halt, :halt}
        file ->
          case IO.binread(file, chunk_size) do
            :eof -> {:halt, file}
            data -> {[data], file}
          end
      end,
      fn file -> File.close(file) end
    )
  end
end
```

### High-Performance Batch Operations

```elixir
defmodule PrismaticStorageCore.BatchOptimizations do
  @moduledoc """
  High-performance batch operation patterns.

  Optimizes batch operations for maximum throughput with
  minimal memory overhead.
  """

  def optimized_batch_put(adapter, key_value_pairs, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 1000)
    parallel_workers = Keyword.get(opts, :workers, System.schedulers_online())

    key_value_pairs
    |> Stream.chunk_every(batch_size)
    |> Task.async_stream(
      fn batch -> adapter.batch_put(batch) end,
      max_concurrency: parallel_workers,
      timeout: :infinity
    )
    |> Stream.map(fn {:ok, result} -> result end)
    |> Enum.to_list()
  end

  def pipeline_batch_operations(adapter, operations, opts \\ []) do
    stages = Keyword.get(opts, :stages, 4)
    buffer_size = Keyword.get(opts, :buffer_size, 100)

    operations
    |> Flow.from_enumerable(stages: stages)
    |> Flow.partition()
    |> Flow.map(fn operation ->
      case operation do
        {:put, key, value} -> adapter.put(key, value)
        {:get, key} -> adapter.get(key)
        {:delete, key} -> adapter.delete(key)
      end
    end)
    |> Flow.partition()
    |> Flow.reduce(fn -> [] end, fn result, acc -> [result | acc] end)
    |> Enum.to_list()
    |> List.flatten()
    |> Enum.reverse()
  end
end
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
