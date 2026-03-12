defmodule PrismaticApi.Monitoring.PrometheusMetrics do
  @moduledoc """
  Prometheus-compatible metrics for Prismatic API.

  Provides comprehensive metrics collection for:
  - HTTP request latency and throughput
  - Cache hit/miss ratios
  - Resource utilization
  - Circuit breaker states
  - Error rates by endpoint

  ## Metric Types

  - **Counter**: Monotonically increasing (requests, errors)
  - **Gauge**: Point-in-time values (connections, queue size)
  - **Histogram**: Distribution of values (latency buckets)
  - **Summary**: Percentile calculations (p50, p95, p99)

  ## Exposed Metrics

  ```
  # HTTP Request Metrics
  prismatic_api_http_requests_total{method, path, status}
  prismatic_api_http_request_duration_seconds{method, path}
  prismatic_api_http_request_size_bytes{method, path}
  prismatic_api_http_response_size_bytes{method, path}

  # Cache Metrics
  prismatic_api_cache_hits_total{cache, level}
  prismatic_api_cache_misses_total{cache}
  prismatic_api_cache_size{cache}
  prismatic_api_cache_memory_bytes{cache}

  # Resource Metrics
  prismatic_api_memory_bytes{type}
  prismatic_api_cpu_utilization_percent
  prismatic_api_process_count
  prismatic_api_ets_memory_bytes

  # Circuit Breaker Metrics
  prismatic_api_circuit_state{name}
  prismatic_api_circuit_trips_total{name}

  # Worker Pool Metrics
  prismatic_api_worker_pool_active
  prismatic_api_worker_pool_queue_size
  prismatic_api_worker_pool_executed_total{status}
  ```

  ## Configuration

  ```elixir
  config :prismatic_api, PrismaticApi.Monitoring.PrometheusMetrics,
    enabled: true,
    prefix: "prismatic_api",
    histogram_buckets: [0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10]
  ```
  """

  use GenServer

  require Logger

  @prefix "prismatic_api"

  # Client API

  @doc """
  Starts the PrometheusMetrics GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns all metrics in Prometheus text format.
  """
  @spec export() :: String.t()
  def export do
    GenServer.call(__MODULE__, :export)
  end

  @doc """
  Returns metrics as a map for programmatic access.
  """
  @spec metrics() :: map()
  def metrics do
    GenServer.call(__MODULE__, :metrics)
  end

  @doc """
  Increments a counter metric.
  """
  @spec inc_counter(atom(), keyword()) :: :ok
  def inc_counter(name, labels \\ []) do
    GenServer.cast(__MODULE__, {:inc_counter, name, labels, 1})
  end

  @doc """
  Increments a counter by a specific amount.
  """
  @spec inc_counter(atom(), keyword(), number()) :: :ok
  def inc_counter(name, labels, amount) do
    GenServer.cast(__MODULE__, {:inc_counter, name, labels, amount})
  end

  @doc """
  Sets a gauge metric value.
  """
  @spec set_gauge(atom(), keyword(), number()) :: :ok
  def set_gauge(name, labels \\ [], value) do
    GenServer.cast(__MODULE__, {:set_gauge, name, labels, value})
  end

  @doc """
  Observes a value for a histogram metric.
  """
  @spec observe_histogram(atom(), keyword(), number()) :: :ok
  def observe_histogram(name, labels \\ [], value) do
    GenServer.cast(__MODULE__, {:observe_histogram, name, labels, value})
  end

  @doc """
  Records HTTP request metrics.
  """
  @spec record_request(map()) :: :ok
  def record_request(attrs) do
    GenServer.cast(__MODULE__, {:record_request, attrs})
  end

  @doc """
  Records cache operation metrics.
  """
  @spec record_cache(atom(), atom(), keyword()) :: :ok
  def record_cache(cache, operation, labels \\ []) do
    GenServer.cast(__MODULE__, {:record_cache, cache, operation, labels})
  end

  # Server callbacks

  @impl true
  def init(opts) do
    config = %{
      enabled: Keyword.get(opts, :enabled, true),
      prefix: Keyword.get(opts, :prefix, @prefix),
      histogram_buckets:
        Keyword.get(opts, :histogram_buckets, [
          0.005,
          0.01,
          0.025,
          0.05,
          0.1,
          0.25,
          0.5,
          1,
          2.5,
          5,
          10
        ])
    }

    state = %{
      config: config,
      counters: %{},
      gauges: %{},
      histograms: %{},
      last_collect: System.monotonic_time()
    }

    # Attach telemetry handlers
    attach_telemetry_handlers()

    # Schedule periodic collection
    schedule_collect()

    {:ok, state}
  end

  @impl true
  def handle_call(:export, _from, state) do
    output = format_prometheus_output(state)
    {:reply, output, state}
  end

  @impl true
  def handle_call(:metrics, _from, state) do
    metrics = %{
      counters: state.counters,
      gauges: state.gauges,
      histograms: format_histograms(state.histograms)
    }

    {:reply, metrics, state}
  end

  @impl true
  def handle_cast({:inc_counter, name, labels, amount}, state) do
    key = {name, Enum.sort(labels)}
    counters = Map.update(state.counters, key, amount, &(&1 + amount))
    {:noreply, %{state | counters: counters}}
  end

  @impl true
  def handle_cast({:set_gauge, name, labels, value}, state) do
    key = {name, Enum.sort(labels)}
    gauges = Map.put(state.gauges, key, value)
    {:noreply, %{state | gauges: gauges}}
  end

  @impl true
  def handle_cast({:observe_histogram, name, labels, value}, state) do
    key = {name, Enum.sort(labels)}

    histogram =
      Map.get(state.histograms, key, %{
        count: 0,
        sum: 0,
        buckets: init_buckets(state.config.histogram_buckets)
      })

    updated =
      histogram
      |> Map.update!(:count, &(&1 + 1))
      |> Map.update!(:sum, &(&1 + value))
      |> Map.update!(:buckets, &update_buckets(&1, value))

    histograms = Map.put(state.histograms, key, updated)
    {:noreply, %{state | histograms: histograms}}
  end

  @impl true
  def handle_cast({:record_request, attrs}, state) do
    method = Map.get(attrs, :method, "GET")
    path = Map.get(attrs, :path, "/")
    status = Map.get(attrs, :status, 200)
    duration = Map.get(attrs, :duration_seconds, 0)
    request_size = Map.get(attrs, :request_size, 0)
    response_size = Map.get(attrs, :response_size, 0)

    labels = [method: method, path: normalize_path(path), status: status_bucket(status)]

    # Update counters
    counters =
      state.counters
      |> Map.update({:http_requests_total, Enum.sort(labels)}, 1, &(&1 + 1))

    # Update histograms
    duration_key =
      {:http_request_duration_seconds, Enum.sort(Keyword.take(labels, [:method, :path]))}

    histogram =
      Map.get(state.histograms, duration_key, %{
        count: 0,
        sum: 0,
        buckets: init_buckets(state.config.histogram_buckets)
      })

    updated_histogram =
      histogram
      |> Map.update!(:count, &(&1 + 1))
      |> Map.update!(:sum, &(&1 + duration))
      |> Map.update!(:buckets, &update_buckets(&1, duration))

    histograms = Map.put(state.histograms, duration_key, updated_histogram)

    # Update gauges for sizes
    gauges =
      state.gauges
      |> Map.put(
        {:http_request_size_bytes, Enum.sort(Keyword.take(labels, [:method, :path]))},
        request_size
      )
      |> Map.put(
        {:http_response_size_bytes, Enum.sort(Keyword.take(labels, [:method, :path]))},
        response_size
      )

    {:noreply, %{state | counters: counters, histograms: histograms, gauges: gauges}}
  end

  @impl true
  def handle_cast({:record_cache, cache, operation, labels}, state) do
    full_labels = Keyword.merge([cache: cache], labels)
    counter_name = :"cache_#{operation}_total"

    counters =
      Map.update(state.counters, {counter_name, Enum.sort(full_labels)}, 1, &(&1 + 1))

    {:noreply, %{state | counters: counters}}
  end

  @impl true
  def handle_info(:collect, state) do
    # Collect system metrics
    state = collect_system_metrics(state)
    schedule_collect()
    {:noreply, state}
  end

  # Telemetry handlers

  defp attach_telemetry_handlers do
    events = [
      # Dispatch events
      [:prismatic_api, :dispatch, :ok],
      [:prismatic_api, :dispatch, :not_found],
      [:prismatic_api, :dispatch, :error],
      [:prismatic_api, :dispatch, :function_error],
      [:prismatic_api, :dispatch, :internal_error],
      # Cache events
      [:prismatic_api, :cache, :hit],
      [:prismatic_api, :cache, :miss],
      [:prismatic_api, :response_cache, :hit],
      [:prismatic_api, :response_cache, :miss],
      [:prismatic_api, :registry_cache, :hit],
      [:prismatic_api, :registry_cache, :miss],
      # Worker pool events
      [:prismatic_api, :worker_pool, :execute, :stop],
      [:prismatic_api, :worker_pool, :execute, :exception],
      # Resource monitor events
      [:prismatic_api, :resource_monitor, :circuit, :open],
      [:prismatic_api, :resource_monitor, :circuit, :close]
    ]

    :telemetry.attach_many(
      "prometheus-metrics-handler",
      events,
      &__MODULE__.handle_telemetry_event/4,
      nil
    )
  end

  @doc false
  def handle_telemetry_event(
         [:prismatic_api, :dispatch, status],
         measurements,
         metadata,
         _config
       ) do
    labels = [
      app_name: Map.get(metadata, :app_name, "unknown"),
      action_name: Map.get(metadata, :action_name, "unknown"),
      status: status
    ]

    inc_counter(:dispatch_total, labels)

    if Map.has_key?(measurements, :duration) do
      duration_seconds = measurements.duration / 1_000_000

      observe_histogram(
        :dispatch_duration_seconds,
        Keyword.take(labels, [:app_name, :action_name]),
        duration_seconds
      )
    end
  end

  def handle_telemetry_event(
         [:prismatic_api, :cache, operation],
         _measurements,
         metadata,
         _config
       ) do
    labels = [level: Map.get(metadata, :level, :unknown)]
    record_cache(:cache_manager, operation, labels)
  end

  def handle_telemetry_event(
         [:prismatic_api, :response_cache, operation],
         _measurements,
         _metadata,
         _config
       ) do
    record_cache(:response_cache, operation, [])
  end

  def handle_telemetry_event(
         [:prismatic_api, :registry_cache, operation],
         _measurements,
         metadata,
         _config
       ) do
    labels = [level: Map.get(metadata, :level, :unknown)]
    record_cache(:registry_cache, operation, labels)
  end

  def handle_telemetry_event(
         [:prismatic_api, :worker_pool, :execute, status],
         measurements,
         _metadata,
         _config
       ) do
    inc_counter(:worker_pool_executed_total, status: status)

    if Map.has_key?(measurements, :duration) do
      # Duration is in native time units
      duration_seconds = measurements.duration / System.convert_time_unit(1, :second, :native)
      observe_histogram(:worker_pool_duration_seconds, [], duration_seconds)
    end
  end

  def handle_telemetry_event(
         [:prismatic_api, :resource_monitor, :circuit, action],
         _measurements,
         metadata,
         _config
       ) do
    reason = Map.get(metadata, :reason, :unknown)
    inc_counter(:circuit_breaker_events_total, action: action, reason: reason)
  end

  def handle_telemetry_event(_event, _measurements, _metadata, _config), do: :ok

  # Private functions

  defp collect_system_metrics(state) do
    # Memory metrics
    memory = :erlang.memory()
    total_mb = Keyword.get(memory, :total, 0) / 1_048_576
    ets_mb = Keyword.get(memory, :ets, 0) / 1_048_576
    processes_mb = Keyword.get(memory, :processes, 0) / 1_048_576
    binary_mb = Keyword.get(memory, :binary, 0) / 1_048_576

    # Process and port counts
    process_count = :erlang.system_info(:process_count)
    port_count = :erlang.system_info(:port_count)

    gauges =
      state.gauges
      |> Map.put({:memory_bytes, [type: :total]}, Keyword.get(memory, :total, 0))
      |> Map.put({:memory_bytes, [type: :ets]}, Keyword.get(memory, :ets, 0))
      |> Map.put({:memory_bytes, [type: :processes]}, Keyword.get(memory, :processes, 0))
      |> Map.put({:memory_bytes, [type: :binary]}, Keyword.get(memory, :binary, 0))
      |> Map.put({:memory_mb, [type: :total]}, Float.round(total_mb, 2))
      |> Map.put({:memory_mb, [type: :ets]}, Float.round(ets_mb, 2))
      |> Map.put({:memory_mb, [type: :processes]}, Float.round(processes_mb, 2))
      |> Map.put({:memory_mb, [type: :binary]}, Float.round(binary_mb, 2))
      |> Map.put({:process_count, []}, process_count)
      |> Map.put({:port_count, []}, port_count)

    # Cache stats
    gauges = collect_cache_stats(gauges)

    # Worker pool stats
    gauges = collect_worker_pool_stats(gauges)

    %{state | gauges: gauges}
  end

  defp collect_cache_stats(gauges) do
    try do
      cache_stats = PrismaticApi.Cache.CacheManager.stats()

      gauges
      |> Map.put({:cache_size, [cache: :cache_manager]}, Map.get(cache_stats, :l2_size, 0))
      |> Map.put(
        {:cache_memory_bytes, [cache: :cache_manager]},
        Map.get(cache_stats, :l2_memory_bytes, 0)
      )
    rescue
      _ -> gauges
    end
  end

  defp collect_worker_pool_stats(gauges) do
    try do
      pool_stats = PrismaticApi.Pools.WorkerPool.stats()

      gauges
      |> Map.put({:worker_pool_active, []}, Map.get(pool_stats, :current_active, 0))
      |> Map.put({:worker_pool_queue_size, []}, Map.get(pool_stats, :current_queue_size, 0))
      |> Map.put({:worker_pool_available, []}, Map.get(pool_stats, :available, 0))
    rescue
      _ -> gauges
    end
  end

  defp format_prometheus_output(state) do
    prefix = state.config.prefix

    lines = []

    # Counters
    counter_lines =
      Enum.flat_map(state.counters, fn {{name, labels}, value} ->
        metric_name = "#{prefix}_#{name}"
        label_str = format_labels(labels)
        ["#{metric_name}#{label_str} #{value}"]
      end)

    # Gauges
    gauge_lines =
      Enum.flat_map(state.gauges, fn {{name, labels}, value} ->
        metric_name = "#{prefix}_#{name}"
        label_str = format_labels(labels)
        ["#{metric_name}#{label_str} #{value}"]
      end)

    # Histograms
    histogram_lines =
      Enum.flat_map(state.histograms, fn {{name, labels}, histogram} ->
        metric_name = "#{prefix}_#{name}"
        base_labels = format_labels(labels)

        bucket_lines =
          Enum.map(histogram.buckets, fn {le, count} ->
            le_str = if le == :inf, do: "+Inf", else: format_number(le)

            bucket_labels =
              if labels == [],
                do: "{le=\"#{le_str}\"}",
                else: String.replace(base_labels, "}", ",le=\"#{le_str}\"}")

            "#{metric_name}_bucket#{bucket_labels} #{count}"
          end)

        sum_line = "#{metric_name}_sum#{base_labels} #{histogram.sum}"
        count_line = "#{metric_name}_count#{base_labels} #{histogram.count}"

        bucket_lines ++ [sum_line, count_line]
      end)

    (lines ++ counter_lines ++ gauge_lines ++ histogram_lines)
    |> Enum.join("\n")
  end

  defp format_labels([]), do: ""

  defp format_labels(labels) do
    pairs =
      labels
      |> Enum.map(fn {k, v} -> "#{k}=\"#{escape_label_value(v)}\"" end)
      |> Enum.join(",")

    "{#{pairs}}"
  end

  defp escape_label_value(value) when is_atom(value), do: Atom.to_string(value)
  defp escape_label_value(value) when is_integer(value), do: Integer.to_string(value)

  defp escape_label_value(value) when is_binary(value) do
    value
    |> String.replace("\\", "\\\\")
    |> String.replace("\"", "\\\"")
    |> String.replace("\n", "\\n")
  end

  defp escape_label_value(value), do: inspect(value)

  defp format_histograms(histograms) do
    Map.new(histograms, fn {{name, labels}, data} ->
      {{name, labels},
       %{
         count: data.count,
         sum: data.sum,
         buckets: Enum.into(data.buckets, %{})
       }}
    end)
  end

  defp init_buckets(boundaries) do
    (boundaries ++ [:inf])
    |> Enum.map(&{&1, 0})
  end

  defp update_buckets(buckets, value) do
    Enum.map(buckets, fn {le, count} ->
      if le == :inf or value <= le do
        {le, count + 1}
      else
        {le, count}
      end
    end)
  end

  defp normalize_path(path) do
    # Normalize dynamic path segments to reduce cardinality
    path
    |> String.replace(~r/\/\d+/, "/:id")
    |> String.replace(
      ~r/\/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/i,
      "/:uuid"
    )
  end

  defp status_bucket(status) when is_integer(status) do
    cond do
      status >= 500 -> "5xx"
      status >= 400 -> "4xx"
      status >= 300 -> "3xx"
      status >= 200 -> "2xx"
      true -> "1xx"
    end
  end

  defp status_bucket(_), do: "unknown"

  defp schedule_collect do
    Process.send_after(self(), :collect, 10_000)
  end

  defp format_number(value) when is_float(value), do: Float.to_string(value)
  defp format_number(value) when is_integer(value), do: Integer.to_string(value) <> ".0"
  defp format_number(value), do: inspect(value)
end
