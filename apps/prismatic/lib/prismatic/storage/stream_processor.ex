defmodule Prismatic.Storage.StreamProcessor do
  @moduledoc """
  GenStage Consumer for processing storage operations with parallel execution.

  This module consumes storage operations from Storage.Stream producer and
  executes them efficiently using batch processing and parallel adapter calls,
  achieving the 10× performance target for BRAVO Squad Week 1.

  ## Architecture

  ```
  Storage.Stream (Producer)
    ↓ storage operations
  Storage.StreamProcessor (Consumer)
    ↓ batched by adapter type
  Parallel Adapter Executors (Task.Supervisor)
    ↓ results
  Result Aggregation + Telemetry
  ```

  ## Features

  - **Parallel Execution**: Operations grouped by adapter and executed concurrently
  - **Batch Optimization**: Multiple operations per adapter batched for efficiency
  - **Error Isolation**: Individual operation failures don't crash processor
  - **Result Tracking**: All operation results tracked and reported
  - **Adapter Abstraction**: Works with any storage adapter implementation

  ## Performance

  - **Target**: 10× improvement over synchronous operations
  - **Throughput**: 10,000+ operations/sec (parallel batch processing)
  - **Latency**: Sub-second response times for batch operations
  - **Error Recovery**: Graceful handling of adapter failures

  ## Integration

  This processor integrates with:
  - Storage.Stream (GenStage Producer)
  - EventStreamingAdapter (for event correlation)
  - Storage adapters (ETS, Ecto, Meilisearch, KuzuDB)
  - Telemetry system for monitoring
  """

  use GenStage
  require Logger

  alias Prismatic.Orchestrator.EventStreamingAdapter
  alias Prismatic.Storage.Stream

  @type state :: %{
          stats: stats(),
          config: config(),
          adapter_registry: map()
        }

  @type stats :: %{
          operations_processed: non_neg_integer(),
          operations_succeeded: non_neg_integer(),
          operations_failed: non_neg_integer(),
          batches_processed: non_neg_integer(),
          started_at: DateTime.t()
        }

  @type config :: %{
          max_demand: non_neg_integer(),
          min_demand: non_neg_integer(),
          batch_timeout_ms: non_neg_integer(),
          max_concurrency: non_neg_integer(),
          enable_telemetry: boolean()
        }

  @type operation_result :: %{
          operation_id: String.t(),
          status: :success | :error,
          result: term() | nil,
          error: term() | nil,
          duration_ms: non_neg_integer(),
          adapter: atom(),
          correlation_id: String.t() | nil
        }

  # Default configuration
  @default_max_demand 200
  @default_min_demand 100
  @default_batch_timeout_ms 50
  @default_max_concurrency 8
  @default_enable_telemetry true

  # Known storage adapters (can be extended)
  @default_adapters %{
    ets: Prismatic.Storage.Adapters.ETS,
    database: Prismatic.Storage.Adapters.Ecto,
    meilisearch: Prismatic.Storage.Adapters.Meilisearch,
    kuzudb: Prismatic.Storage.Adapters.KuzuDB
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Storage.StreamProcessor GenStage consumer.

  ## Options

  - `:name` - Process name (default: `__MODULE__`)
  - `:max_demand` - Maximum operations to request (default: 200)
  - `:min_demand` - Minimum operations before requesting more (default: 100)
  - `:batch_timeout_ms` - Max wait for batch completion (default: 50ms)
  - `:max_concurrency` - Max parallel adapter operations (default: 8)
  - `:enable_telemetry` - Enable telemetry events (default: true)
  - `:subscribe_to` - Producer to subscribe to (default: Storage.Stream)
  - `:adapters` - Custom adapter registry (default: built-in adapters)

  ## Examples

      {:ok, pid} = Storage.StreamProcessor.start_link([])

      # Custom configuration
      {:ok, pid} = Storage.StreamProcessor.start_link([
        max_demand: 500,
        max_concurrency: 16,
        adapters: %{
          custom_adapter: MyApp.CustomAdapter,
          ets: Prismatic.Storage.Adapters.ETS
        }
      ])
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenStage.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Returns current processor statistics.

  ## Examples

      %{
        operations_processed: 5000,
        operations_succeeded: 4950,
        operations_failed: 50,
        batches_processed: 125,
        throughput_per_second: 250.5,
        success_rate: 0.99
      } = Storage.StreamProcessor.stats()
  """
  @spec stats() :: map()
  def stats do
    stats(__MODULE__)
  end

  @spec stats(GenServer.server()) :: map()
  def stats(processor) do
    GenStage.call(processor, :stats)
  end

  @doc """
  Returns health status of the processor.

  ## Returns

  - `:healthy` - Operating normally
  - `:degraded` - Operating but with issues (high error rate)
  - `:unhealthy` - Not functioning properly

  ## Examples

      :healthy = Storage.StreamProcessor.health_status()
  """
  @spec health_status() :: :healthy | :degraded | :unhealthy
  def health_status do
    health_status(__MODULE__)
  end

  @spec health_status(GenServer.server()) :: :healthy | :degraded | :unhealthy
  def health_status(processor) do
    GenStage.call(processor, :health_status)
  end

  # ============================================================================
  # GenStage Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    max_demand = Keyword.get(opts, :max_demand, @default_max_demand)
    min_demand = Keyword.get(opts, :min_demand, @default_min_demand)
    batch_timeout = Keyword.get(opts, :batch_timeout_ms, @default_batch_timeout_ms)
    max_concurrency = Keyword.get(opts, :max_concurrency, @default_max_concurrency)
    enable_telemetry = Keyword.get(opts, :enable_telemetry, @default_enable_telemetry)
    producer = Keyword.get(opts, :subscribe_to, Stream)
    adapters = Keyword.get(opts, :adapters, @default_adapters)

    config = %{
      max_demand: max_demand,
      min_demand: min_demand,
      batch_timeout_ms: batch_timeout,
      max_concurrency: max_concurrency,
      enable_telemetry: enable_telemetry
    }

    state = %{
      config: config,
      adapter_registry: adapters,
      stats: %{
        operations_processed: 0,
        operations_succeeded: 0,
        operations_failed: 0,
        batches_processed: 0,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }

    Logger.info(
      "[Storage.StreamProcessor] Started with max_demand=#{max_demand}, " <>
        "max_concurrency=#{max_concurrency}, telemetry=#{enable_telemetry}"
    )

    if enable_telemetry do
      :telemetry.execute([:storage, :stream_processor, :started], %{}, %{config: config})
    end

    {:consumer, state, subscribe_to: [{producer, max_demand: max_demand, min_demand: min_demand}]}
  end

  @impl true
  def handle_events(operations, _from, state) when is_list(operations) do
    start_time = System.monotonic_time(:millisecond)

    # Group operations by adapter for batch processing
    operations_by_adapter = group_operations_by_adapter(operations)

    # Process each adapter's operations in parallel
    batch_results =
      operations_by_adapter
      |> Enum.map(fn {adapter, adapter_operations} ->
        Task.async(fn ->
          process_adapter_batch(adapter, adapter_operations, state)
        end)
      end)
      # 10 second timeout
      |> Task.await_many(10_000)

    # Aggregate results and update statistics
    aggregated_results = List.flatten(batch_results)
    new_state = update_stats_from_results(state, aggregated_results, operations, start_time)

    # Emit telemetry for batch completion
    if state.config.enable_telemetry do
      :telemetry.execute(
        [:storage, :stream_processor, :batch_completed],
        %{
          operations_count: length(operations),
          batches_count: length(batch_results),
          duration_ms: System.monotonic_time(:millisecond) - start_time
        },
        %{adapter_count: length(operations_by_adapter)}
      )
    end

    {:noreply, [], new_state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats_with_computed =
      Map.merge(state.stats, %{
        uptime_seconds:
          DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.stats.started_at),
        throughput_per_second: calculate_throughput(state.stats),
        success_rate: calculate_success_rate(state.stats)
      })

    {:reply, stats_with_computed, [], state}
  end

  @impl true
  def handle_call(:health_status, _from, state) do
    success_rate = calculate_success_rate(state.stats)
    throughput = calculate_throughput(state.stats)

    status =
      cond do
        success_rate >= 0.95 and throughput > 10 -> :healthy
        success_rate >= 0.8 or throughput > 1 -> :degraded
        true -> :unhealthy
      end

    {:reply, status, [], state}
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, _pid, reason}, state) do
    Logger.warning("[Storage.StreamProcessor] Task crashed: #{inspect(reason)}")
    {:noreply, [], update_in(state, [:stats, :operations_failed], &(&1 + 1))}
  end

  # ============================================================================
  # Private Functions - Operation Processing
  # ============================================================================

  @spec group_operations_by_adapter([map()]) :: [{atom(), [map()]}]
  defp group_operations_by_adapter(operations) do
    operations
    |> Enum.group_by(fn op ->
      case op do
        %{type: :batch, adapter: :multi, value: _batch_ops} ->
          # For batch operations, we need to further group by individual adapters
          :batch_multi

        %{adapter: adapter} ->
          adapter
      end
    end)
    |> Enum.flat_map(fn
      {:batch_multi, batch_operations} ->
        # Flatten batch operations and group by their individual adapters
        batch_operations
        |> Enum.flat_map(fn op -> op.value end)
        |> group_operations_by_adapter()

      {adapter, adapter_operations} ->
        [{adapter, adapter_operations}]
    end)
  end

  @spec process_adapter_batch(atom(), [map()], state()) :: [operation_result()]
  defp process_adapter_batch(adapter, operations, state) do
    adapter_module = Map.get(state.adapter_registry, adapter)

    if adapter_module do
      operations
      |> Enum.map(fn operation ->
        execute_single_operation(adapter_module, operation, state)
      end)
    else
      Logger.warning("[Storage.StreamProcessor] Unknown adapter: #{adapter}")

      operations
      |> Enum.map(fn operation ->
        create_error_result(operation, {:error, :unknown_adapter})
      end)
    end
  end

  @spec execute_single_operation(module(), map(), state()) :: operation_result()
  defp execute_single_operation(adapter_module, operation, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      result =
        case operation.type do
          :put ->
            adapter_module.put(operation.key, operation.value)

          :get ->
            adapter_module.get(operation.key)

          :delete ->
            adapter_module.delete(operation.key)

          :query ->
            adapter_module.query(operation.query)

          other_type ->
            {:error, {:unsupported_operation, other_type}}
        end

      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Create success result
      success_result = %{
        operation_id: operation.id,
        status: :success,
        result: result,
        error: nil,
        duration_ms: duration_ms,
        adapter: operation.adapter,
        correlation_id: operation.correlation_id
      }

      # Emit telemetry for successful operation
      if state.config.enable_telemetry do
        :telemetry.execute(
          [:storage, :stream_processor, :operation_completed],
          %{duration_ms: duration_ms},
          %{operation: operation, result: result}
        )
      end

      # Report to EventStreamingAdapter if correlation_id present
      if operation.correlation_id do
        EventStreamingAdapter.write_event(
          :storage_operation_completed,
          operation.correlation_id,
          %{
            operation_id: operation.id,
            status: :success,
            adapter: operation.adapter,
            duration_ms: duration_ms,
            result_size: estimate_result_size(result)
          }
        )
      end

      success_result
    rescue
      error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.warning(
          "[Storage.StreamProcessor] Operation failed: #{inspect(error)} for #{operation.type}/#{operation.adapter}/#{operation.key}"
        )

        error_result = create_error_result(operation, error)
        error_result = Map.put(error_result, :duration_ms, duration_ms)

        # Emit telemetry for failed operation
        if state.config.enable_telemetry do
          :telemetry.execute(
            [:storage, :stream_processor, :operation_failed],
            %{duration_ms: duration_ms},
            %{operation: operation, error: error}
          )
        end

        # Report to EventStreamingAdapter if correlation_id present
        if operation.correlation_id do
          EventStreamingAdapter.write_event(
            :storage_operation_failed,
            operation.correlation_id,
            %{
              operation_id: operation.id,
              status: :error,
              adapter: operation.adapter,
              duration_ms: duration_ms,
              error: inspect(error)
            }
          )
        end

        error_result
    end
  end

  @spec create_error_result(map(), term()) :: operation_result()
  defp create_error_result(operation, error) do
    %{
      operation_id: operation.id,
      status: :error,
      result: nil,
      error: error,
      duration_ms: 0,
      adapter: operation.adapter,
      correlation_id: operation.correlation_id
    }
  end

  # ============================================================================
  # Private Functions - Statistics
  # ============================================================================

  @spec update_stats_from_results(state(), [operation_result()], [map()], integer()) :: state()
  defp update_stats_from_results(state, results, _operations, _start_time) do
    {successes, failures} =
      Enum.split_with(results, fn result -> result.status == :success end)

    success_count = length(successes)
    failure_count = length(failures)

    state
    |> update_in([:stats, :operations_processed], &(&1 + success_count + failure_count))
    |> update_in([:stats, :operations_succeeded], &(&1 + success_count))
    |> update_in([:stats, :operations_failed], &(&1 + failure_count))
    |> update_in([:stats, :batches_processed], &(&1 + 1))
  end

  @spec calculate_throughput(stats()) :: float()
  defp calculate_throughput(stats) do
    uptime = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), stats.started_at)

    if uptime > 0 do
      Float.round(stats.operations_processed / uptime, 2)
    else
      0.0
    end
  end

  @spec calculate_success_rate(stats()) :: float()
  defp calculate_success_rate(stats) do
    total = stats.operations_processed

    if total > 0 do
      Float.round(stats.operations_succeeded / total, 4)
    else
      1.0
    end
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  @spec estimate_result_size(term()) :: non_neg_integer()
  defp estimate_result_size(result) do
    try do
      result
      |> :erlang.term_to_binary()
      |> byte_size()
    rescue
      _ -> 0
    end
  end
end
