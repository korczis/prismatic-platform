defmodule PrismaticStorage.MetricsCollector do
  @moduledoc """
  Background service that periodically collects and aggregates metrics from all
  Prismatic Storage adapters and emits telemetry events for real-time chart updates.

  This service ensures that the chart data APIs always have fresh, accurate metrics
  by continuously monitoring storage operations and system health.
  """

  use GenServer
  require Logger
  alias PrismaticStorage.ChartData

  # 2 seconds
  @default_collection_interval 2_000
  # 1 minute
  @default_aggregation_window 60_000

  defstruct [
    :collection_interval,
    :aggregation_window,
    :metrics_history,
    :start_time,
    :collection_count
  ]

  ## Public API

  @doc "Start the metrics collector service"
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Get the current collection statistics"
  @spec get_stats() :: {:ok, term()} | {:error, term()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  @doc "Force immediate metrics collection"
  @spec collect_now() :: term()
  def collect_now do
    GenServer.cast(__MODULE__, :collect_now)
  end

  @doc "Update collection interval"
  @spec set_collection_interval(term()) :: term()
  def set_collection_interval(interval) when is_integer(interval) and interval > 0 do
    GenServer.cast(__MODULE__, {:set_collection_interval, interval})
  end

  ## GenServer Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(opts) do
    collection_interval = Keyword.get(opts, :collection_interval, @default_collection_interval)
    aggregation_window = Keyword.get(opts, :aggregation_window, @default_aggregation_window)

    state = %__MODULE__{
      collection_interval: collection_interval,
      aggregation_window: aggregation_window,
      metrics_history: [],
      start_time: DateTime.utc_now() |> DateTime.truncate(:second),
      collection_count: 0
    }

    # Start the collection timer
    schedule_collection(collection_interval)

    Logger.info("MetricsCollector started with interval: #{collection_interval}ms")
    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:get_stats, _from, state) do
    uptime =
      DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.start_time, :second)

    stats = %{
      uptime_seconds: uptime,
      collection_count: state.collection_count,
      collection_interval: state.collection_interval,
      aggregation_window: state.aggregation_window,
      metrics_history_size: length(state.metrics_history),
      collections_per_minute: if(uptime > 0, do: state.collection_count * 60 / uptime, else: 0)
    }

    {:reply, stats, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast(:collect_now, state) do
    new_state = collect_metrics(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:set_collection_interval, interval}, state) do
    Logger.info("Updating collection interval to #{interval}ms")
    new_state = %{state | collection_interval: interval}
    schedule_collection(interval)
    {:noreply, new_state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:collect_metrics, state) do
    new_state = collect_metrics(state)
    schedule_collection(state.collection_interval)
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, _pid, _reason}, state) do
    # Handle adapter process failures gracefully
    Logger.warning("Adapter process went down, continuing metrics collection")
    {:noreply, state}
  end

  ## Private Functions

  defp schedule_collection(interval) do
    Process.send_after(self(), :collect_metrics, interval)
  end

  defp collect_metrics(state) do
    try do
      # Collect comprehensive metrics
      chart_data = ChartData.get_realtime_data()

      # Create metrics snapshot
      snapshot = %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        operations_per_second: chart_data.operations_analytics.current_ops_per_second,
        average_latency: chart_data.latency_analytics.average_latency,
        error_rate: chart_data.error_tracking.total_error_rate,
        cpu_utilization: chart_data.system_health.cpu.utilization,
        memory_utilization: chart_data.system_health.memory.utilization,
        storage_utilization: chart_data.capacity_planning.storage.current_utilization,
        healthy_adapters: chart_data.adapter_performance.summary.healthy_adapters,
        total_adapters: chart_data.adapter_performance.summary.total_adapters,
        adapter_details: format_adapter_details(chart_data.adapter_performance.adapters)
      }

      # Add to history
      new_history =
        [snapshot | state.metrics_history]
        |> Enum.take(trunc(state.aggregation_window / state.collection_interval))

      # Emit telemetry events for real-time updates
      emit_metrics_telemetry(snapshot, chart_data)

      # Broadcast to Phoenix PubSub for LiveView updates
      broadcast_metrics_update(snapshot)

      # Calculate derived metrics from history
      derived_metrics = calculate_derived_metrics(new_history)
      emit_derived_metrics_telemetry(derived_metrics)

      %{state | metrics_history: new_history, collection_count: state.collection_count + 1}
    rescue
      error ->
        Logger.error("Error collecting metrics: #{inspect(error)}")

        # Emit error telemetry
        :telemetry.execute(
          [:prismatic_storage, :metrics_collector, :error],
          %{error_count: 1},
          %{error: inspect(error), timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
        )

        state
    end
  end

  defp format_adapter_details(adapters) do
    Enum.map(adapters, fn adapter ->
      %{
        name: adapter.name,
        healthy: adapter.healthy,
        operations_per_second: adapter.operations_per_second,
        response_time: adapter.response_time,
        error_rate: adapter.error_rate,
        memory_usage_mb: adapter.memory_usage_mb
      }
    end)
  end

  defp emit_metrics_telemetry(snapshot, chart_data) do
    # Emit primary metrics telemetry
    :telemetry.execute(
      [:prismatic_storage, :metrics_collector, :snapshot],
      %{
        operations_per_second: snapshot.operations_per_second,
        average_latency: snapshot.average_latency,
        error_rate: snapshot.error_rate,
        cpu_utilization: snapshot.cpu_utilization,
        memory_utilization: snapshot.memory_utilization,
        healthy_adapters: snapshot.healthy_adapters
      },
      %{
        timestamp: snapshot.timestamp,
        total_adapters: snapshot.total_adapters,
        chart_data: chart_data
      }
    )

    # Emit adapter-specific telemetry
    Enum.each(snapshot.adapter_details, fn adapter ->
      :telemetry.execute(
        [:prismatic_storage, :adapter, :metrics],
        %{
          operations_per_second: adapter.operations_per_second,
          response_time: adapter.response_time,
          error_rate: adapter.error_rate,
          memory_usage_mb: adapter.memory_usage_mb
        },
        %{
          adapter_name: adapter.name,
          healthy: adapter.healthy,
          timestamp: snapshot.timestamp
        }
      )
    end)
  end

  defp broadcast_metrics_update(snapshot) do
    try do
      # Broadcast to PubSub for LiveView real-time updates
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "storage_metrics",
        {:metrics_update, snapshot}
      )

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "analytics_updates",
        {:analytics_update, snapshot}
      )
    rescue
      error ->
        Logger.debug("PubSub not available for metrics broadcast: #{inspect(error)}")
    end
  end

  defp calculate_derived_metrics(history) when length(history) < 2, do: %{}

  defp calculate_derived_metrics(history) do
    # Calculate trends and aggregates from recent history
    operations_trend = calculate_trend(history, :operations_per_second)
    latency_trend = calculate_trend(history, :average_latency)
    error_trend = calculate_trend(history, :error_rate)

    # Calculate averages over the window
    avg_operations = calculate_average(history, :operations_per_second)
    avg_latency = calculate_average(history, :average_latency)
    avg_error_rate = calculate_average(history, :error_rate)

    # Calculate percentiles for latency
    latency_values = Enum.map(history, & &1.average_latency)
    p95_latency = calculate_percentile(latency_values, 95)
    p99_latency = calculate_percentile(latency_values, 99)

    # Calculate stability metrics
    operations_stability = calculate_stability(history, :operations_per_second)
    latency_stability = calculate_stability(history, :average_latency)

    %{
      operations_trend: operations_trend,
      latency_trend: latency_trend,
      error_trend: error_trend,
      avg_operations: avg_operations,
      avg_latency: avg_latency,
      avg_error_rate: avg_error_rate,
      p95_latency: p95_latency,
      p99_latency: p99_latency,
      operations_stability: operations_stability,
      latency_stability: latency_stability,
      window_size: length(history),
      time_span_seconds: calculate_time_span(history)
    }
  end

  defp emit_derived_metrics_telemetry(derived_metrics) when map_size(derived_metrics) == 0,
    do: :ok

  defp emit_derived_metrics_telemetry(derived_metrics) do
    :telemetry.execute(
      [:prismatic_storage, :metrics_collector, :derived],
      %{
        operations_trend: derived_metrics.operations_trend,
        latency_trend: derived_metrics.latency_trend,
        error_trend: derived_metrics.error_trend,
        avg_operations: derived_metrics.avg_operations,
        avg_latency: derived_metrics.avg_latency,
        p95_latency: derived_metrics.p95_latency,
        p99_latency: derived_metrics.p99_latency
      },
      %{
        window_size: derived_metrics.window_size,
        time_span_seconds: derived_metrics.time_span_seconds,
        operations_stability: derived_metrics.operations_stability,
        latency_stability: derived_metrics.latency_stability
      }
    )
  end

  defp calculate_trend(history, _field) when length(history) < 3, do: 0.0

  defp calculate_trend(history, field) do
    # Simple linear trend calculation
    values = Enum.map(history, &Map.get(&1, field, 0))
    n = length(values)

    x_sum = Enum.sum(1..n)
    y_sum = Enum.sum(values)
    xy_sum = Enum.with_index(values, 1) |> Enum.map(fn {y, x} -> x * y end) |> Enum.sum()
    x2_sum = Enum.sum(Enum.map(1..n, &(&1 * &1)))

    if n * x2_sum - x_sum * x_sum != 0 do
      slope = (n * xy_sum - x_sum * y_sum) / (n * x2_sum - x_sum * x_sum)
      Float.round(slope, 4)
    else
      0.0
    end
  end

  defp calculate_average(history, field) do
    values = Enum.map(history, &Map.get(&1, field, 0))

    case values do
      [] -> 0.0
      _ -> Float.round(Enum.sum(values) / length(values), 2)
    end
  end

  defp calculate_percentile(values, _percentile) when values == [], do: 0.0

  defp calculate_percentile(values, percentile) do
    sorted = Enum.sort(values)
    index = trunc(percentile / 100 * length(sorted))
    index = min(index, length(sorted) - 1)
    Float.round(Enum.at(sorted, index, 0), 2)
  end

  defp calculate_stability(history, _field) when length(history) < 2, do: 1.0

  defp calculate_stability(history, field) do
    values = Enum.map(history, &Map.get(&1, field, 0))
    mean = Enum.sum(values) / length(values)

    if mean > 0 do
      variance = Enum.sum(Enum.map(values, fn v -> (v - mean) * (v - mean) end)) / length(values)
      coefficient_of_variation = :math.sqrt(variance) / mean
      stability = max(0.0, 1.0 - coefficient_of_variation)
      Float.round(stability, 3)
    else
      1.0
    end
  end

  defp calculate_time_span([]), do: 0
  defp calculate_time_span([_single]), do: 0

  defp calculate_time_span(history) do
    oldest = List.last(history)
    newest = List.first(history)
    DateTime.diff(newest.timestamp, oldest.timestamp, :second)
  end
end
