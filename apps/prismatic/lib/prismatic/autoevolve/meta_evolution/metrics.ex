defmodule Prismatic.AutoEvolve.MetaEvolution.Metrics do
  @moduledoc """
  Comprehensive Metrics Collection and Telemetry for 3NL Meta-Evolution Framework

  Provides real-time metrics collection, aggregation, and export for all three levels
  of the meta-evolution system. Supports multiple export formats and telemetry
  integration for monitoring system performance and evolution progress.

  ## Features

  - **Multi-level Tracking**: Separate metrics for L1, L2, L3, and Orchestrator
  - **Real-time Aggregation**: Running statistics with configurable windows
  - **Multiple Export Formats**: Prometheus, Graphite, JSON, CSV, InfluxDB
  - **History Retention**: Configurable retention with automatic cleanup
  - **Alert Thresholds**: Configurable alerts for performance monitoring
  - **Telemetry Integration**: Automatic telemetry event emission

  ## Metric Categories

  ### Level 1 (Component Evolution)
  - `l1_iteration_count` - Number of L1 evolution cycles
  - `l1_fitness_score` - Current L1 fitness score (0.0-1.0)
  - `l1_convergence_rate` - Rate of convergence towards target
  - `l1_components_evolved` - Number of components evolved per cycle
  - `l1_execution_time_ms` - Time taken for L1 evolution cycle

  ### Level 2 (Evolution of Evolution)
  - `l2_iteration_count` - Number of L2 evolution cycles
  - `l2_parameter_optimization_score` - Quality of parameter optimization
  - `l2_mechanism_effectiveness` - Effectiveness of evolutionary mechanisms
  - `l2_l1_improvement_rate` - Rate of L1 improvement due to L2 changes
  - `l2_execution_time_ms` - Time taken for L2 evolution cycle

  ### Level 3 (Meta-Evolution)
  - `l3_iteration_count` - Number of L3 evolution cycles
  - `l3_meta_optimization_score` - Quality of meta-optimization
  - `l3_system_stability` - Overall system stability measure
  - `l3_convergence_acceleration` - Rate of convergence improvement
  - `l3_execution_time_ms` - Time taken for L3 evolution cycle

  ### Orchestrator
  - `global_iteration_count` - Total orchestration cycles
  - `global_convergence_score` - Overall system convergence
  - `active_level_distribution` - Distribution of activity across levels
  - `orchestration_overhead_ms` - Time spent on coordination
  - `backpropagation_effectiveness` - Effectiveness of level coordination

  ## Usage Examples

      # Record basic metric
      Metrics.record(:l1_fitness_score, 0.85, %{level: 1, component: "agents"})

      # Record with detailed tags
      Metrics.record(:l1_execution_time_ms, 1250, %{
        level: 1,
        iteration: 42,
        component_count: 15,
        convergence_status: "improving"
      })

      # Get current summary
      summary = Metrics.summary()

      # Export to Prometheus
      prometheus_text = Metrics.export_prometheus()

      # Export to multiple formats
      {:ok, data} = Metrics.export(:json, include_history: true)
      {:ok, csv} = Metrics.export(:csv, metrics: [:l1_fitness_score, :l2_parameter_optimization_score])

      # Get specific metric history
      history = Metrics.get_history(:l1_fitness_score, limit: 100, since: ~U[2024-01-01 00:00:00Z])

      # Configure alerts
      Metrics.set_alert_threshold(:l1_fitness_score, :below, 0.5, "L1 fitness critically low")

      # Get aggregated statistics
      stats = Metrics.get_statistics(:l1_execution_time_ms, window: :last_hour)
      # => %{mean: 1205.3, median: 1180, p95: 1450, p99: 1680, stddev: 125.7}
  """

  use GenServer
  require Logger

  @type metric :: %{
          name: atom(),
          value: number(),
          tags: map(),
          timestamp: DateTime.t()
        }

  @type export_format :: :prometheus | :graphite | :json | :csv | :influxdb

  @type alert_condition :: :above | :below | :equals

  @type alert_threshold :: %{
          metric: atom(),
          condition: alert_condition(),
          value: number(),
          message: String.t(),
          enabled: boolean()
        }

  @type aggregation_window :: :last_minute | :last_hour | :last_day | :all_time

  @default_config %{
    max_metrics: 10_000,
    retention_hours: 24,
    export_interval_ms: 60_000,
    cleanup_interval_ms: 300_000,
    enable_telemetry: true,
    alert_check_interval_ms: 30_000,
    aggregation_windows: [:last_minute, :last_hour, :last_day]
  }

  defstruct [
    :config,
    :metrics,
    :aggregations,
    :alert_thresholds,
    :last_cleanup,
    :started_at
  ]

  # Client API

  @spec start_link(map()) :: GenServer.on_start()
  def start_link(config \\ %{}) do
    GenServer.start_link(__MODULE__, config, name: __MODULE__)
  end

  @spec record(GenServer.server(), atom(), number(), map()) :: :ok
  def record(server \\ __MODULE__, metric_name, value, tags \\ %{}) do
    GenServer.cast(server, {:record, metric_name, value, tags})
  end

  @spec record_level_metric(GenServer.server(), 1..3, atom(), number(), map()) :: :ok
  def record_level_metric(server \\ __MODULE__, level, metric_name, value, tags \\ %{}) do
    prefixed_name = :"l#{level}_#{metric_name}"
    enhanced_tags = Map.put(tags, :level, level)
    record(server, prefixed_name, value, enhanced_tags)
  end

  @spec record_orchestrator_metric(GenServer.server(), atom(), number(), map()) :: :ok
  def record_orchestrator_metric(server \\ __MODULE__, metric_name, value, tags \\ %{}) do
    prefixed_name = :"orchestrator_#{metric_name}"
    enhanced_tags = Map.put(tags, :component, :orchestrator)
    record(server, prefixed_name, value, enhanced_tags)
  end

  @spec summary(GenServer.server()) :: map()
  def summary(server \\ __MODULE__) do
    GenServer.call(server, :summary, 5_000)
  end

  @spec export(GenServer.server(), export_format(), keyword()) ::
          {:ok, String.t() | map()} | {:error, term()}
  def export(server \\ __MODULE__, format, opts \\ []) do
    GenServer.call(server, {:export, format, opts}, 5_000)
  end

  @spec export_prometheus(GenServer.server()) :: String.t()
  def export_prometheus(server \\ __MODULE__) do
    case export(server, :prometheus) do
      {:ok, text} -> text
      {:error, _} -> ""
    end
  end

  @spec get_history(GenServer.server(), atom(), keyword()) :: list(metric())
  def get_history(server \\ __MODULE__, metric_name, opts \\ []) do
    GenServer.call(server, {:get_history, metric_name, opts}, 5_000)
  end

  @spec get_statistics(GenServer.server(), atom(), keyword()) :: map() | {:error, term()}
  def get_statistics(server \\ __MODULE__, metric_name, opts \\ []) do
    GenServer.call(server, {:get_statistics, metric_name, opts}, 5_000)
  end

  @spec set_alert_threshold(GenServer.server(), atom(), alert_condition(), number(), String.t()) ::
          :ok
  def set_alert_threshold(server \\ __MODULE__, metric_name, condition, value, message) do
    GenServer.call(server, {:set_alert_threshold, metric_name, condition, value, message}, 5_000)
  end

  @spec get_alert_status(GenServer.server()) :: list(map())
  def get_alert_status(server \\ __MODULE__) do
    GenServer.call(server, :get_alert_status, 5_000)
  end

  @spec clear_metrics(GenServer.server()) :: :ok
  def clear_metrics(server \\ __MODULE__) do
    GenServer.call(server, :clear_metrics, 5_000)
  end

  # GenServer Callbacks

  @impl true
  def init(config) do
    merged_config = Map.merge(@default_config, config)

    initial_state = %__MODULE__{
      config: merged_config,
      metrics: [],
      aggregations: %{},
      alert_thresholds: %{},
      last_cleanup: DateTime.utc_now(),
      started_at: DateTime.utc_now()
    }

    # Schedule periodic tasks
    if merged_config.cleanup_interval_ms > 0 do
      Process.send_after(self(), :cleanup, merged_config.cleanup_interval_ms)
    end

    if merged_config.alert_check_interval_ms > 0 do
      Process.send_after(self(), :check_alerts, merged_config.alert_check_interval_ms)
    end

    Logger.info("3NL Metrics collection initialized successfully")
    {:ok, initial_state}
  end

  @impl true
  def handle_cast({:record, metric_name, value, tags}, state) do
    now = DateTime.utc_now()

    metric = %{
      name: metric_name,
      value: value,
      tags: tags,
      timestamp: now
    }

    # Add to metrics list with size limit
    updated_metrics = [metric | Enum.take(state.metrics, state.config.max_metrics - 1)]

    # Update aggregations
    updated_aggregations = update_aggregations(state.aggregations, metric, state.config)

    # Emit telemetry event if enabled
    if state.config.enable_telemetry do
      :telemetry.execute(
        [:prismatic, :meta_evolution, :metric, :recorded],
        %{value: value},
        %{metric_name: metric_name, tags: tags}
      )
    end

    updated_state = %{state | metrics: updated_metrics, aggregations: updated_aggregations}

    {:noreply, updated_state}
  end

  @impl true
  def handle_call(:summary, _from, state) do
    summary = %{
      total_metrics: length(state.metrics),
      metrics_by_level: get_metrics_by_level(state.metrics),
      recent_metrics: Enum.take(state.metrics, 10),
      aggregations: state.aggregations,
      alert_thresholds_count: map_size(state.alert_thresholds),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
      last_cleanup: state.last_cleanup,
      config: state.config
    }

    {:reply, summary, state}
  end

  @impl true
  def handle_call({:export, format, opts}, _from, state) do
    result =
      case format do
        :prometheus -> export_prometheus_format(state.metrics, opts)
        :graphite -> export_graphite_format(state.metrics, opts)
        :json -> export_json_format(state, opts)
        :csv -> export_csv_format(state.metrics, opts)
        :influxdb -> export_influxdb_format(state.metrics, opts)
        _ -> {:error, {:unsupported_format, format}}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_history, metric_name, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    since = Keyword.get(opts, :since)

    history =
      state.metrics
      |> Enum.filter(&(&1.name == metric_name))
      |> filter_by_timestamp(since)
      |> Enum.take(limit)

    {:reply, history, state}
  end

  @impl true
  def handle_call({:get_statistics, metric_name, opts}, _from, state) do
    window = Keyword.get(opts, :window, :last_hour)

    case Map.get(state.aggregations, metric_name) do
      nil ->
        {:reply, {:error, :metric_not_found}, state}

      aggregations ->
        case Map.get(aggregations, window) do
          nil -> {:reply, {:error, :window_not_found}, state}
          stats -> {:reply, stats, state}
        end
    end
  end

  @impl true
  def handle_call({:set_alert_threshold, metric_name, condition, value, message}, _from, state) do
    alert = %{
      metric: metric_name,
      condition: condition,
      value: value,
      message: message,
      enabled: true,
      created_at: DateTime.utc_now()
    }

    updated_thresholds = Map.put(state.alert_thresholds, metric_name, alert)
    updated_state = %{state | alert_thresholds: updated_thresholds}

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call(:get_alert_status, _from, state) do
    status = check_all_alerts(state.metrics, state.alert_thresholds)
    {:reply, status, state}
  end

  @impl true
  def handle_call(:clear_metrics, _from, state) do
    updated_state = %{state | metrics: [], aggregations: %{}}

    Logger.info("Cleared all 3NL metrics")
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    updated_state = perform_cleanup(state)

    # Schedule next cleanup
    Process.send_after(self(), :cleanup, state.config.cleanup_interval_ms)

    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:check_alerts, state) do
    alerts = check_all_alerts(state.metrics, state.alert_thresholds)

    # Log triggered alerts
    Enum.each(alerts, fn alert ->
      if alert.triggered do
        Logger.warning("3NL Alert: #{alert.message} (#{alert.metric}: #{alert.current_value})")

        if state.config.enable_telemetry do
          :telemetry.execute(
            [:prismatic, :meta_evolution, :alert, :triggered],
            %{value: alert.current_value},
            %{metric: alert.metric, message: alert.message}
          )
        end
      end
    end)

    # Schedule next alert check
    Process.send_after(self(), :check_alerts, state.config.alert_check_interval_ms)

    {:noreply, state}
  end

  # Private Functions

  defp get_metrics_by_level(metrics) do
    metrics
    |> Enum.group_by(fn metric ->
      cond do
        String.starts_with?(Atom.to_string(metric.name), "l1_") -> :level_1
        String.starts_with?(Atom.to_string(metric.name), "l2_") -> :level_2
        String.starts_with?(Atom.to_string(metric.name), "l3_") -> :level_3
        String.starts_with?(Atom.to_string(metric.name), "orchestrator_") -> :orchestrator
        true -> :other
      end
    end)
    |> Enum.map(fn {level, level_metrics} ->
      {level, length(level_metrics)}
    end)
    |> Enum.into(%{})
  end

  defp update_aggregations(current_aggregations, metric, config) do
    Enum.reduce(config.aggregation_windows, current_aggregations, fn window, acc ->
      window_metrics = get_metrics_for_window(current_aggregations, metric.name, window)
      window_metrics = [metric | window_metrics]

      stats = calculate_statistics(window_metrics)

      # Ensure the metric name key exists before using put_in
      acc = Map.put_new(acc, metric.name, %{})
      put_in(acc, [metric.name, window], stats)
    end)
  end

  defp get_metrics_for_window(aggregations, metric_name, window) do
    case get_in(aggregations, [metric_name, window]) do
      nil -> []
      %{raw_values: values} -> values || []
      _ -> []
    end
  end

  # Note: This is always called with a non-empty list (metric is prepended in update_aggregations)
  defp calculate_statistics([_ | _] = metrics) do
    values = Enum.map(metrics, & &1.value)
    sorted_values = Enum.sort(values)
    count = length(values)

    %{
      count: count,
      sum: Enum.sum(values),
      mean: Enum.sum(values) / count,
      median: calculate_median(sorted_values),
      min: Enum.min(values),
      max: Enum.max(values),
      p95: calculate_percentile(sorted_values, 95),
      p99: calculate_percentile(sorted_values, 99),
      stddev: calculate_stddev(values),
      # Keep last 100 for detailed analysis
      raw_values: Enum.take(metrics, 100),
      last_updated: DateTime.utc_now()
    }
  end

  defp calculate_median([]), do: 0

  defp calculate_median(sorted_values) do
    count = length(sorted_values)
    middle = div(count, 2)

    if rem(count, 2) == 0 do
      (Enum.at(sorted_values, middle - 1) + Enum.at(sorted_values, middle)) / 2
    else
      Enum.at(sorted_values, middle)
    end
  end

  defp calculate_percentile([], _), do: 0

  defp calculate_percentile(sorted_values, percentile) do
    count = length(sorted_values)
    index = trunc(count * percentile / 100) - 1
    index = max(0, min(index, count - 1))
    Enum.at(sorted_values, index)
  end

  defp calculate_stddev(values) when length(values) <= 1, do: 0

  defp calculate_stddev(values) do
    mean = Enum.sum(values) / length(values)

    variance =
      Enum.reduce(values, 0, fn x, acc -> acc + :math.pow(x - mean, 2) end) / length(values)

    :math.sqrt(variance)
  end

  defp filter_by_timestamp(metrics, nil), do: metrics

  defp filter_by_timestamp(metrics, since) do
    Enum.filter(metrics, fn metric ->
      DateTime.compare(metric.timestamp, since) != :lt
    end)
  end

  defp perform_cleanup(state) do
    cutoff_time = DateTime.add(DateTime.utc_now(), -state.config.retention_hours * 3600, :second)

    filtered_metrics =
      Enum.filter(state.metrics, fn metric ->
        DateTime.compare(metric.timestamp, cutoff_time) != :lt
      end)

    cleanup_count = length(state.metrics) - length(filtered_metrics)

    if cleanup_count > 0 do
      Logger.debug("Cleaned up #{cleanup_count} old metrics")
    end

    %{state | metrics: filtered_metrics, last_cleanup: DateTime.utc_now()}
  end

  defp check_all_alerts(metrics, alert_thresholds) do
    Enum.map(alert_thresholds, fn {metric_name, alert} ->
      if alert.enabled do
        check_single_alert(metrics, alert)
      else
        %{metric: metric_name, triggered: false, enabled: false}
      end
    end)
  end

  defp check_single_alert(metrics, alert) do
    recent_metrics =
      metrics
      |> Enum.filter(&(&1.name == alert.metric))
      |> Enum.take(10)

    case recent_metrics do
      [] ->
        %{metric: alert.metric, triggered: false, reason: "no_data"}

      [latest | _] ->
        triggered =
          case alert.condition do
            :above -> latest.value > alert.value
            :below -> latest.value < alert.value
            :equals -> latest.value == alert.value
          end

        %{
          metric: alert.metric,
          triggered: triggered,
          current_value: latest.value,
          threshold_value: alert.value,
          condition: alert.condition,
          message: alert.message,
          timestamp: latest.timestamp
        }
    end
  end

  # Export Format Implementations

  defp export_prometheus_format(metrics, opts) do
    recent_metrics = Keyword.get(opts, :limit, 1000)

    lines =
      metrics
      |> Enum.take(recent_metrics)
      |> Enum.map(&format_prometheus_metric/1)
      |> Enum.join("\n")

    {:ok, lines}
  end

  defp format_prometheus_metric(metric) do
    tags_str =
      metric.tags
      |> Enum.map(fn {k, v} -> "#{k}=\"#{escape_prometheus_value(v)}\"" end)
      |> Enum.join(",")

    tags_part = if tags_str == "", do: "", else: "{#{tags_str}}"

    "meta_evolution_#{metric.name}#{tags_part} #{metric.value} #{DateTime.to_unix(metric.timestamp, :millisecond)}"
  end

  defp escape_prometheus_value(value) when is_binary(value) do
    value
    |> String.replace("\\", "\\\\")
    |> String.replace("\"", "\\\"")
    |> String.replace("\n", "\\n")
  end

  defp escape_prometheus_value(value), do: to_string(value)

  defp export_graphite_format(metrics, opts) do
    recent_metrics = Keyword.get(opts, :limit, 1000)
    prefix = Keyword.get(opts, :prefix, "meta_evolution")

    lines =
      metrics
      |> Enum.take(recent_metrics)
      |> Enum.map(&format_graphite_metric(&1, prefix))
      |> Enum.join("\n")

    {:ok, lines}
  end

  defp format_graphite_metric(metric, prefix) do
    path_parts =
      [prefix, Atom.to_string(metric.name)]
      |> Enum.concat(format_graphite_tags(metric.tags))

    path = Enum.join(path_parts, ".")
    timestamp = DateTime.to_unix(metric.timestamp)

    "#{path} #{metric.value} #{timestamp}"
  end

  defp format_graphite_tags(tags) do
    Enum.map(tags, fn {k, v} -> "#{k}.#{v}" end)
  end

  defp export_json_format(state, opts) do
    include_history = Keyword.get(opts, :include_history, false)
    include_aggregations = Keyword.get(opts, :include_aggregations, true)

    data = %{
      summary: %{
        total_metrics: length(state.metrics),
        uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
        last_cleanup: state.last_cleanup
      },
      recent_metrics: Enum.take(state.metrics, 100)
    }

    data =
      if include_aggregations do
        Map.put(data, :aggregations, state.aggregations)
      else
        data
      end

    data =
      if include_history do
        Map.put(data, :all_metrics, state.metrics)
      else
        data
      end

    {:ok, data}
  end

  defp export_csv_format(metrics, opts) do
    limit = Keyword.get(opts, :limit, 1000)
    specific_metrics = Keyword.get(opts, :metrics, [])

    filtered_metrics =
      if specific_metrics != [] do
        Enum.filter(metrics, fn m -> m.name in specific_metrics end)
      else
        metrics
      end

    csv_data =
      filtered_metrics
      |> Enum.take(limit)
      |> Enum.map(&format_csv_row/1)
      |> Enum.join("\n")

    header = "timestamp,metric_name,value,tags"
    {:ok, header <> "\n" <> csv_data}
  end

  defp format_csv_row(metric) do
    tags_str =
      metric.tags
      |> Enum.map(fn {k, v} -> "#{k}:#{v}" end)
      |> Enum.join(";")

    "#{DateTime.to_iso8601(metric.timestamp)},#{metric.name},#{metric.value},\"#{tags_str}\""
  end

  defp export_influxdb_format(metrics, opts) do
    limit = Keyword.get(opts, :limit, 1000)
    measurement = Keyword.get(opts, :measurement, "meta_evolution")

    lines =
      metrics
      |> Enum.take(limit)
      |> Enum.map(&format_influxdb_metric(&1, measurement))
      |> Enum.join("\n")

    {:ok, lines}
  end

  defp format_influxdb_metric(metric, measurement) do
    tags_str =
      metric.tags
      |> Enum.map(fn {k, v} -> "#{k}=#{escape_influxdb_value(v)}" end)
      |> Enum.join(",")

    tags_part = if tags_str == "", do: "", else: ",#{tags_str}"
    timestamp = DateTime.to_unix(metric.timestamp, :nanosecond)

    "#{measurement}#{tags_part} #{metric.name}=#{metric.value} #{timestamp}"
  end

  defp escape_influxdb_value(value) when is_binary(value) do
    if String.contains?(value, [" ", ",", "="]) do
      "\"#{String.replace(value, "\"", "\\\"")}\""
    else
      value
    end
  end

  defp escape_influxdb_value(value), do: to_string(value)
end
