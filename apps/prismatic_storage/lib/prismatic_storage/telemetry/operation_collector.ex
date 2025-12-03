defmodule PrismaticStorage.Telemetry.OperationCollector do
  @moduledoc """
  GenServer that collects and aggregates storage operation metrics.

  Tracks operation counts across different storage adapters with
  configurable collection intervals for performance monitoring.
  """

  use GenServer
  require Logger

  defstruct interval: 5_000,
            paused: false,
            operation_counts: %{},
            collection_count: 0,
            # PLAT-343: Throughput history tracking
            throughput_history: [],
            max_history_points: 60,
            # PLAT-344: Latency tracking
            latency_samples: [],
            max_latency_samples: 1000,
            # PLAT-345: Error tracking
            error_counts: %{},
            errors_by_type: %{},
            errors_by_adapter: %{}

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @spec get_metrics(GenServer.server()) :: map()
  def get_metrics(server \\ __MODULE__) do
    GenServer.call(server, :get_metrics, 30_000)
  end

  @doc """
  Get metrics filtered by specific adapter.

  Returns a map with the following keys:
  - `:operation_count` - Total operations for this adapter
  - `:error_count` - Total errors for this adapter
  - `:error_rate` - Error rate as percentage
  - `:avg_latency_ms` - Average latency in milliseconds
  - `:throughput_history` - Historical throughput data points

  ## Example

      metrics = PrismaticStorage.Telemetry.OperationCollector.get_metrics_by_adapter(:meilisearch)
      # => %{operation_count: 1234, error_count: 5, error_rate: 0.41, avg_latency_ms: 45.2, ...}

  """
  @spec get_metrics_by_adapter(atom(), GenServer.server()) :: map()
  def get_metrics_by_adapter(adapter, server \\ __MODULE__) do
    GenServer.call(server, {:get_metrics_by_adapter, adapter}, 30_000)
  end

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init(opts) do
    interval = Keyword.get(opts, :interval, 5_000)
    Logger.info("Starting OperationCollector (interval: #{interval}ms)")

    :telemetry.attach_many(
      "operation-collector",
      [
        [:prismatic_storage, :operation, :start],
        [:prismatic_storage, :operation, :stop],
        [:prismatic_storage, :operation, :exception]
      ],
      &__MODULE__.handle_telemetry_event/4,
      %{}
    )

    state = %__MODULE__{interval: interval}
    Process.send_after(self(), :aggregate_metrics, interval)
    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  def handle_call(:get_metrics, _from, state) do
    # Calculate latency percentiles from samples
    latency_percentiles = calculate_latency_percentiles(state.latency_samples)

    # Calculate error rate
    total_ops = Map.values(state.operation_counts) |> Enum.sum()
    total_errors = Map.values(state.error_counts) |> Enum.sum()

    error_rate =
      if total_ops > 0 do
        Float.round(total_errors / total_ops * 100, 2)
      else
        0.0
      end

    metrics = %{
      operation_counts: state.operation_counts,
      collection_count: state.collection_count,
      # PLAT-343: Throughput history
      throughput_history: state.throughput_history,
      # PLAT-344: Latency metrics
      latency_samples: state.latency_samples,
      avg_latency_ms: latency_percentiles.avg,
      p50_latency_ms: latency_percentiles.p50,
      p95_latency_ms: latency_percentiles.p95,
      p99_latency_ms: latency_percentiles.p99,
      # PLAT-345: Error metrics
      total_errors: total_errors,
      error_rate: error_rate,
      errors_by_type: state.errors_by_type,
      errors_by_adapter: state.errors_by_adapter
    }

    {:reply, metrics, state}
  end

  @impl true
  def handle_call({:get_metrics_by_adapter, adapter}, _from, state) do
    # Filter metrics for specific adapter
    adapter_key = to_string(adapter)

    # Filter operation counts for this adapter
    adapter_ops =
      state.operation_counts
      |> Enum.filter(fn {key, _} -> String.contains?(to_string(key), adapter_key) end)
      |> Map.new()
      |> Map.values()
      |> Enum.sum()

    # Filter error counts for this adapter
    adapter_errors = Map.get(state.errors_by_adapter, adapter, 0)

    # Filter latency samples for this adapter (metadata should contain adapter info)
    adapter_latencies =
      state.latency_samples
      |> Enum.filter(fn sample ->
        case sample do
          %{adapter: ^adapter} -> true
          _ -> false
        end
      end)

    latency_percentiles = calculate_latency_percentiles(adapter_latencies)

    # Calculate adapter-specific error rate
    error_rate =
      if adapter_ops > 0 do
        Float.round(adapter_errors / adapter_ops * 100, 2)
      else
        0.0
      end

    # Filter throughput history for this adapter
    adapter_throughput =
      state.throughput_history
      |> Enum.map(fn point ->
        adapter_count =
          Map.get(point, :by_adapter, %{})
          |> Map.get(adapter, 0)

        %{point | operations_per_second: adapter_count}
      end)

    metrics = %{
      adapter: adapter,
      operation_count: adapter_ops,
      error_count: adapter_errors,
      error_rate: error_rate,
      avg_latency_ms: latency_percentiles.avg,
      p50_latency_ms: latency_percentiles.p50,
      p95_latency_ms: latency_percentiles.p95,
      p99_latency_ms: latency_percentiles.p99,
      throughput_history: adapter_throughput
    }

    {:reply, metrics, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:aggregate_metrics, %{paused: true} = state) do
    Process.send_after(self(), :aggregate_metrics, state.interval)
    {:noreply, state}
  end

  @impl true
  def handle_info(:aggregate_metrics, state) do
    # PLAT-343: Track throughput history
    total_ops = Map.values(state.operation_counts) |> Enum.sum()

    ops_per_second =
      if state.collection_count > 0 do
        total_ops / (state.collection_count * (state.interval / 1000.0))
      else
        0.0
      end

    # Add current throughput to history
    throughput_point = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      ops_per_second: Float.round(ops_per_second, 2),
      total_operations: total_ops
    }

    # Keep only last max_history_points
    new_history =
      [throughput_point | state.throughput_history]
      |> Enum.take(state.max_history_points)

    emit_operation_metrics(state)

    Process.send_after(self(), :aggregate_metrics, state.interval)

    {:noreply,
     %{
       state
       | collection_count: state.collection_count + 1,
         throughput_history: new_history
     }}
  end

  @impl true
  def handle_info(:pause_collection, state) do
    {:noreply, %{state | paused: true}}
  end

  @impl true
  def handle_info(:resume_collection, state) do
    Process.send_after(self(), :aggregate_metrics, state.interval)
    {:noreply, %{state | paused: false}}
  end

  @impl true
  def handle_info({:increment_operation, operation_type}, state) do
    new_counts = Map.update(state.operation_counts, operation_type, 1, &(&1 + 1))
    {:noreply, %{state | operation_counts: new_counts}}
  end

  @impl true
  def handle_info({:record_latency, latency_ms, metadata}, state) do
    # PLAT-344: Add latency sample
    sample = %{
      latency_ms: latency_ms,
      operation_type: Map.get(metadata, :operation_type),
      adapter: Map.get(metadata, :adapter),
      timestamp: System.system_time(:millisecond)
    }

    # Keep only last max_latency_samples
    new_samples =
      [sample | state.latency_samples]
      |> Enum.take(state.max_latency_samples)

    {:noreply, %{state | latency_samples: new_samples}}
  end

  @impl true
  def handle_info({:record_error, error_type, adapter, _metadata}, state) do
    # PLAT-345: Track error counts
    new_error_counts = Map.update(state.error_counts, :total, 1, &(&1 + 1))
    new_errors_by_type = Map.update(state.errors_by_type, error_type, 1, &(&1 + 1))
    new_errors_by_adapter = Map.update(state.errors_by_adapter, adapter, 1, &(&1 + 1))

    {:noreply,
     %{
       state
       | error_counts: new_error_counts,
         errors_by_type: new_errors_by_type,
         errors_by_adapter: new_errors_by_adapter
     }}
  end

  # Telemetry event handlers

  def handle_telemetry_event(
        [:prismatic_storage, :operation, :start],
        _measurements,
        metadata,
        _config
      ) do
    # Track operation start time for latency calculation
    operation_id = Map.get(metadata, :operation_id)
    Process.put({:operation_start, operation_id}, System.monotonic_time(:millisecond))
  end

  def handle_telemetry_event(
        [:prismatic_storage, :operation, :stop],
        _measurements,
        metadata,
        _config
      ) do
    # PLAT-344: Track latency
    operation_id = Map.get(metadata, :operation_id)
    start_time = Process.get({:operation_start, operation_id})

    if start_time do
      latency_ms = System.monotonic_time(:millisecond) - start_time
      Process.delete({:operation_start, operation_id})

      # ARCHER SUPREME: Safe PID-based messaging
      safe_send({:record_latency, latency_ms, metadata})
    end

    # Track operation count
    operation_type = Map.get(metadata, :operation_type, :unknown)
    safe_send({:increment_operation, operation_type})
  end

  def handle_telemetry_event(
        [:prismatic_storage, :operation, :exception],
        _measurements,
        metadata,
        _config
      ) do
    # PLAT-345: Track errors
    Logger.warning("Operation exception: #{inspect(metadata)}")

    error_type = Map.get(metadata, :error_type) || Map.get(metadata, :kind) || :unknown
    adapter = Map.get(metadata, :adapter, :unknown)

    # ARCHER SUPREME: Safe PID-based messaging
    safe_send({:record_error, error_type, adapter, metadata})
  end

  # ARCHER SUPREME: Safe send that doesn't crash if collector not available
  defp safe_send(message) do
    case Process.whereis(__MODULE__) do
      nil ->
        Logger.debug("OperationCollector not running, skipping message: #{inspect(message)}")
        :ok

      pid when is_pid(pid) ->
        send(pid, message)
        :ok
    end
  end

  defp emit_operation_metrics(state) do
    total_ops =
      state.operation_counts
      |> Map.values()
      |> Enum.sum()

    :telemetry.execute(
      [:prismatic_storage, :operations, :summary],
      %{total_operations: total_ops, collection_count: state.collection_count},
      %{collector: __MODULE__, timestamp: System.system_time()}
    )
  end

  # PLAT-344: Calculate latency percentiles from samples
  defp calculate_latency_percentiles([]), do: %{avg: 0.0, p50: 0.0, p95: 0.0, p99: 0.0}

  defp calculate_latency_percentiles(samples) when is_list(samples) do
    latencies = Enum.map(samples, & &1.latency_ms) |> Enum.sort()
    count = length(latencies)

    if count == 0 do
      %{avg: 0.0, p50: 0.0, p95: 0.0, p99: 0.0}
    else
      avg = (Enum.sum(latencies) / count) |> Float.round(2)
      p50 = percentile(latencies, 0.50)
      p95 = percentile(latencies, 0.95)
      p99 = percentile(latencies, 0.99)

      %{avg: avg, p50: p50, p95: p95, p99: p99}
    end
  end

  defp percentile(sorted_list, p) when p >= 0 and p <= 1 do
    count = length(sorted_list)

    if count == 0 do
      0.0
    else
      index = ((count - 1) * p) |> Float.floor() |> trunc()
      value = Enum.at(sorted_list, index, 0.0)
      # Ensure value is a float before rounding
      (value * 1.0) |> Float.round(2)
    end
  end
end
