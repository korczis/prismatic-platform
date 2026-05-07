defmodule PrismaticPerimeter.Monitoring.MetricsCollector do
  @moduledoc """
  Prometheus metrics collection and export for Prismatic Perimeter.

  Provides comprehensive metrics for monitoring system health,
  performance, and security events.

  ## Metrics Categories
  - System health metrics
  - API performance metrics
  - Security event metrics
  - Business metrics
  - Resource utilization
  """

  use GenServer
  require Logger

  # Metric types
  @counter_metrics [
    :api_requests_total,
    :api_errors_total,
    :auth_attempts_total,
    :auth_failures_total,
    :rate_limit_rejections_total,
    :attack_surface_scans_total,
    :compliance_assessments_total,
    :threat_intel_queries_total
  ]

  @histogram_metrics [
    :api_request_duration_ms,
    :scan_duration_seconds,
    :risk_calculation_duration_ms,
    :database_query_duration_ms,
    :external_api_duration_ms
  ]

  @gauge_metrics [
    :active_monitors,
    :discovered_assets,
    :critical_vulnerabilities,
    :high_risk_assets,
    :compliance_score,
    :memory_usage_mb,
    :cpu_usage_percent,
    :database_connections,
    :health_status,
    :component_health
  ]

  @summary_metrics [
    :response_size_bytes,
    :request_size_bytes,
    :batch_processing_size
  ]

  # --- Public API ---

  @doc """
  Starts the metrics collector.
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records a counter metric.
  """
  @spec increment(atom(), number(), keyword()) :: :ok
  def increment(metric, value \\ 1, labels \\ []) when metric in @counter_metrics do
    GenServer.cast(__MODULE__, {:increment, metric, value, labels})
  end

  @doc """
  Records a histogram observation.
  """
  @spec observe(atom(), number(), keyword()) :: :ok
  def observe(metric, value, labels \\ []) when metric in @histogram_metrics do
    GenServer.cast(__MODULE__, {:observe, metric, value, labels})
  end

  @doc """
  Sets a gauge value.
  """
  @spec set_gauge(atom(), number(), keyword()) :: :ok
  def set_gauge(metric, value, labels \\ []) when metric in @gauge_metrics do
    GenServer.cast(__MODULE__, {:set_gauge, metric, value, labels})
  end

  @doc """
  Records a summary observation.
  """
  @spec record_summary(atom(), number(), keyword()) :: :ok
  def record_summary(metric, value, labels \\ []) when metric in @summary_metrics do
    GenServer.cast(__MODULE__, {:record_summary, metric, value, labels})
  end

  @doc """
  Exports metrics in Prometheus format.
  """
  @spec export() :: String.t()
  def export do
    GenServer.call(__MODULE__, :export, 5_000)
  end

  @doc """
  Gets current metrics snapshot.
  """
  @spec get_metrics() :: map()
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  @doc """
  Records API request metrics.
  """
  @spec record_request(map()) :: :ok
  def record_request(%{
        method: method,
        path: path,
        status: status,
        duration_ms: duration,
        response_size: size
      }) do
    labels = [
      method: method,
      path: normalize_path(path),
      status_class: status_class(status)
    ]

    increment(:api_requests_total, 1, labels)

    if status >= 400 do
      increment(:api_errors_total, 1, labels)
    end

    observe(:api_request_duration_ms, duration, labels)
    record_summary(:response_size_bytes, size, labels)
  end

  @doc """
  Records authentication metrics.
  """
  @spec record_auth_attempt(boolean(), atom()) :: :ok
  def record_auth_attempt(success, method) do
    increment(:auth_attempts_total, 1, method: method)

    unless success do
      increment(:auth_failures_total, 1, method: method)
    end
  end

  @doc """
  Records scan metrics.
  """
  @spec record_scan(String.t(), number(), map()) :: :ok
  def record_scan(domain, duration_seconds, results) do
    increment(:attack_surface_scans_total, 1, domain: domain)
    observe(:scan_duration_seconds, duration_seconds, domain: domain)

    # Update discovered assets gauge
    set_gauge(:discovered_assets, Map.get(results, :total_assets, 0), domain: domain)

    # Update vulnerability gauges
    set_gauge(:critical_vulnerabilities, Map.get(results, :critical_vulns, 0), domain: domain)
    set_gauge(:high_risk_assets, Map.get(results, :high_risk_count, 0), domain: domain)
  end

  @doc """
  Records system metrics.
  """
  @spec record_system_metrics() :: :ok
  def record_system_metrics do
    # Memory usage
    memory = :erlang.memory(:total)
    set_gauge(:memory_usage_mb, div(memory, 1_048_576), [])

    # CPU usage (simplified)
    cpu_usage = :cpu_sup.util() |> elem(0)
    set_gauge(:cpu_usage_percent, cpu_usage, [])

    # Database connections
    # This would query your connection pool
    set_gauge(:database_connections, get_db_connection_count(), [])
  end

  # --- GenServer Callbacks ---

  @impl true
  def init(_opts) do
    # Initialize metrics storage - only if it doesn't exist
    metrics_table = case :ets.whereis(:metrics) do
      :undefined -> :ets.new(:metrics, [:set, :named_table, :public])
      existing -> existing
    end

    # Initialize all metric types
    initialize_metrics(metrics_table)

    # Schedule periodic system metrics collection
    schedule_system_metrics()

    state = %{
      metrics_table: metrics_table,
      counters: %{},
      histograms: %{},
      gauges: %{},
      summaries: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_cast({:increment, metric, value, labels}, state) do
    key = {metric, labels}
    current = Map.get(state.counters, key, 0)
    new_counters = Map.put(state.counters, key, current + value)

    :ets.insert(:metrics, {{:counter, metric, labels}, current + value})

    {:noreply, %{state | counters: new_counters}}
  end

  @impl true
  def handle_cast({:observe, metric, value, labels}, state) do
    key = {metric, labels}
    observations = Map.get(state.histograms, key, [])
    new_histograms = Map.put(state.histograms, key, [value | observations])

    # Update histogram buckets in ETS
    update_histogram(metric, labels, value)

    {:noreply, %{state | histograms: new_histograms}}
  end

  @impl true
  def handle_cast({:set_gauge, metric, value, labels}, state) do
    key = {metric, labels}
    new_gauges = Map.put(state.gauges, key, value)

    :ets.insert(:metrics, {{:gauge, metric, labels}, value})

    {:noreply, %{state | gauges: new_gauges}}
  end

  @impl true
  def handle_cast({:record_summary, metric, value, labels}, state) do
    key = {metric, labels}
    observations = Map.get(state.summaries, key, [])
    new_summaries = Map.put(state.summaries, key, [value | observations])

    # Update summary statistics in ETS
    update_summary(metric, labels, value)

    {:noreply, %{state | summaries: new_summaries}}
  end

  @impl true
  def handle_call(:export, _from, state) do
    prometheus_output = generate_prometheus_format(state)
    {:reply, prometheus_output, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = %{
      counters: state.counters,
      histograms: calculate_histogram_stats(state.histograms),
      gauges: state.gauges,
      summaries: calculate_summary_stats(state.summaries)
    }
    {:reply, metrics, state}
  end

  @impl true
  def handle_info(:collect_system_metrics, state) do
    record_system_metrics()
    schedule_system_metrics()
    {:noreply, state}
  end

  # --- Private Functions ---

  defp initialize_metrics(table) do
    # Initialize counters
    Enum.each(@counter_metrics, fn metric ->
      :ets.insert(table, {{:counter, metric, []}, 0})
    end)

    # Initialize histograms with buckets
    Enum.each(@histogram_metrics, fn metric ->
      :ets.insert(table, {{:histogram, metric, []}, %{buckets: [], sum: 0, count: 0}})
    end)

    # Initialize gauges
    Enum.each(@gauge_metrics, fn metric ->
      :ets.insert(table, {{:gauge, metric, []}, 0})
    end)

    # Initialize summaries
    Enum.each(@summary_metrics, fn metric ->
      :ets.insert(table, {{:summary, metric, []}, %{values: [], sum: 0, count: 0}})
    end)
  end

  defp update_histogram(metric, labels, value) do
    case :ets.lookup(:metrics, {:histogram, metric, labels}) do
      [{_, data}] ->
        new_data = %{
          buckets: [value | Map.get(data, :buckets, [])],
          sum: Map.get(data, :sum, 0) + value,
          count: Map.get(data, :count, 0) + 1
        }
        :ets.insert(:metrics, {{:histogram, metric, labels}, new_data})
      [] ->
        :ets.insert(:metrics, {{:histogram, metric, labels}, %{buckets: [value], sum: value, count: 1}})
    end
  end

  defp update_summary(metric, labels, value) do
    case :ets.lookup(:metrics, {:summary, metric, labels}) do
      [{_, data}] ->
        values = Map.get(data, :values, [])
        # Keep only last 100 values for summary
        new_values = Enum.take([value | values], 100)
        new_data = %{
          values: new_values,
          sum: Map.get(data, :sum, 0) + value,
          count: Map.get(data, :count, 0) + 1
        }
        :ets.insert(:metrics, {{:summary, metric, labels}, new_data})
      [] ->
        :ets.insert(:metrics, {{:summary, metric, labels}, %{values: [value], sum: value, count: 1}})
    end
  end

  defp generate_prometheus_format(state) do
    lines = []

    # Export counters
    lines = lines ++ generate_counter_lines(state.counters)

    # Export histograms
    lines = lines ++ generate_histogram_lines(state.histograms)

    # Export gauges
    lines = lines ++ generate_gauge_lines(state.gauges)

    # Export summaries
    lines = lines ++ generate_summary_lines(state.summaries)

    Enum.join(lines, "\n")
  end

  defp generate_counter_lines(counters) do
    counters
    |> Enum.map(fn {{metric, labels}, value} ->
      labels_str = format_labels(labels)
      "prismatic_perimeter_#{metric}#{labels_str} #{value}"
    end)
  end

  defp generate_histogram_lines(histograms) do
    histograms
    |> Enum.flat_map(fn {{metric, labels}, observations} ->
      stats = calculate_stats(observations)
      labels_str = format_labels(labels)

      bucket_label = if labels_str == "", do: "{le=\"+Inf\"}", else: labels_str <> ",le=\"+Inf\"}"

      [
        "prismatic_perimeter_#{metric}_sum#{labels_str} #{stats.sum}",
        "prismatic_perimeter_#{metric}_count#{labels_str} #{stats.count}",
        "prismatic_perimeter_#{metric}_bucket#{bucket_label} #{stats.count}"
      ]
    end)
  end

  defp generate_gauge_lines(gauges) do
    gauges
    |> Enum.map(fn {{metric, labels}, value} ->
      labels_str = format_labels(labels)
      "prismatic_perimeter_#{metric}#{labels_str} #{value}"
    end)
  end

  defp generate_summary_lines(summaries) do
    summaries
    |> Enum.flat_map(fn {{metric, labels}, observations} ->
      stats = calculate_stats(observations)
      labels_str = format_labels(labels)

      [
        "prismatic_perimeter_#{metric}_sum#{labels_str} #{stats.sum}",
        "prismatic_perimeter_#{metric}_count#{labels_str} #{stats.count}"
      ]
    end)
  end

  defp format_labels([]), do: ""
  defp format_labels(labels) do
    labels_str = labels
    |> Enum.map(fn {k, v} -> "#{k}=\"#{v}\"" end)
    |> Enum.join(",")

    "{#{labels_str}}"
  end

  defp calculate_stats([]), do: %{sum: 0, count: 0, mean: 0}
  defp calculate_stats(observations) do
    sum = Enum.sum(observations)
    count = length(observations)
    %{
      sum: sum,
      count: count,
      mean: sum / count
    }
  end

  defp calculate_histogram_stats(histograms) do
    Map.new(histograms, fn {key, observations} ->
      {key, calculate_stats(observations)}
    end)
  end

  defp calculate_summary_stats(summaries) do
    Map.new(summaries, fn {key, observations} ->
      sorted = Enum.sort(observations)
      {key, %{
        min: List.first(sorted),
        max: List.last(sorted),
        median: Enum.at(sorted, div(length(sorted), 2)),
        count: length(observations)
      }}
    end)
  end

  defp normalize_path(path) do
    # Normalize paths for cardinality control
    path
    |> String.replace(~r/\/\d+/, "/:id")  # Replace numeric IDs
    |> String.replace(~r/\/[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}/, "/:uuid")  # Replace UUIDs
  end

  defp status_class(status) when status < 300, do: "2xx"
  defp status_class(status) when status < 400, do: "3xx"
  defp status_class(status) when status < 500, do: "4xx"
  defp status_class(_), do: "5xx"

  defp get_db_connection_count do
    try do
      %{pool_size: pool_size} = Ecto.Adapters.SQL.query!(Prismatic.Repo, "SELECT 1", [])
      pool_size
    rescue
      _ ->
        case Process.whereis(Prismatic.Repo) do
          nil -> 0
          _pid ->
            pool_size = Application.get_env(:prismatic, Prismatic.Repo, [])
                        |> Keyword.get(:pool_size, 10)
            pool_size
        end
    end
  end

  defp schedule_system_metrics do
    Process.send_after(self(), :collect_system_metrics, :timer.seconds(30))
  end
end
