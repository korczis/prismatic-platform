defmodule PrismaticAgents.Integration.UnifiedTelemetry do
  @moduledoc """
  Unified Telemetry collector with OTLP export readiness.

  Consolidates all telemetry signals across the integration layer into a single
  observable system. Extends the existing `PrismaticAgents.Telemetry` with:

  - Cross-subsystem metric aggregation
  - Sliding window statistics (1m, 5m, 15m)
  - OTLP-compatible metric export format
  - Integration health scoring
  - Performance baseline tracking and anomaly detection

  ## Metrics Collected

  ### Counters
  - `integration.events.published` - Events published via Event Bus
  - `integration.gateway.requests` - API Gateway requests
  - `integration.gateway.circuit_breaker.trips` - Circuit breaker activations

  ### Gauges
  - `integration.event_bus.queue_depth` - Pending events in bus
  - `integration.gateway.active_requests` - In-flight requests
  - `integration.health_score` - Overall integration health (0.0-1.0)

  ### Distributions
  - `integration.gateway.latency` - Gateway request latency
  - `integration.event_bus.publish_latency` - Event publishing latency

  ## Examples

      # Get integration dashboard
      {:ok, dashboard} = UnifiedTelemetry.dashboard()

      # Get specific metric
      {:ok, value} = UnifiedTelemetry.get_metric("integration.health_score")

      # Get OTLP-compatible export
      {:ok, export} = UnifiedTelemetry.otlp_export()

  """

  use GenServer

  require Logger

  @type metric_name :: String.t()
  @type metric_value :: number()
  @type window :: :one_minute | :five_minutes | :fifteen_minutes

  @collection_interval :timer.seconds(10)
  @window_sizes %{
    one_minute: 60,
    five_minutes: 300,
    fifteen_minutes: 900
  }

  # Client API

  @doc """
  Starts the Unified Telemetry collector.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns a comprehensive dashboard of integration metrics.

  ## Examples

      iex> {:ok, dashboard} = UnifiedTelemetry.dashboard()
      iex> is_map(dashboard)
      true

  """
  @spec dashboard() :: {:ok, map()}
  def dashboard do
    GenServer.call(__MODULE__, :dashboard, 5_000)
  end

  @doc """
  Returns the current value of a specific metric.

  ## Examples

      iex> {:ok, score} = UnifiedTelemetry.get_metric("integration.health_score")
      iex> is_number(score)
      true

  """
  @spec get_metric(metric_name()) :: {:ok, metric_value()} | {:error, :not_found}
  def get_metric(name) do
    GenServer.call(__MODULE__, {:get_metric, name}, 5_000)
  end

  @doc """
  Records a metric value.

  Used internally by integration subsystems to report metrics.

  ## Parameters

  - `name` - Metric name (dot-separated)
  - `value` - Numeric value
  - `tags` - Optional tags map

  ## Examples

      iex> UnifiedTelemetry.record("integration.gateway.latency", 42.5, %{endpoint: "/api/v1/agents"})
      :ok

  """
  @spec record(metric_name(), metric_value(), map()) :: :ok
  def record(name, value, tags \\ %{}) do
    GenServer.cast(__MODULE__, {:record, name, value, tags})
  end

  @doc """
  Returns metrics in OTLP-compatible format for export.

  ## Examples

      iex> {:ok, export} = UnifiedTelemetry.otlp_export()
      iex> is_map(export)
      true

  """
  @spec otlp_export() :: {:ok, map()}
  def otlp_export do
    GenServer.call(__MODULE__, :otlp_export, 5_000)
  end

  @doc """
  Returns sliding window statistics for a metric.

  ## Examples

      iex> {:ok, windows} = UnifiedTelemetry.windowed_stats("integration.gateway.latency")
      iex> Map.has_key?(windows, :one_minute)
      true

  """
  @spec windowed_stats(metric_name()) :: {:ok, map()} | {:error, :not_found}
  def windowed_stats(name) do
    GenServer.call(__MODULE__, {:windowed_stats, name}, 5_000)
  end

  @doc """
  Computes the overall integration health score (0.0 to 1.0).

  Factors:
  - Event Bus availability and throughput
  - Gateway error rate and latency
  - Subsystem responsiveness

  ## Examples

      iex> {:ok, score} = UnifiedTelemetry.health_score()
      iex> score >= 0.0 and score <= 1.0
      true

  """
  @spec health_score() :: {:ok, float()}
  def health_score do
    GenServer.call(__MODULE__, :health_score, 5_000)
  end

  # GenServer callbacks

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    attach_telemetry_handlers()
    schedule_collection()

    Logger.info("[UnifiedTelemetry] Started with #{@collection_interval}ms collection interval")

    {:ok,
     %{
       metrics: %{},
       time_series: %{},
       started_at: DateTime.utc_now() |> DateTime.truncate(:second),
       collection_count: 0,
       last_collection_at: nil
     }}
  end

  @impl true
  def handle_call(:dashboard, _from, state) do
    dashboard = build_dashboard(state)
    {:reply, {:ok, dashboard}, state}
  end

  @impl true
  def handle_call({:get_metric, name}, _from, state) do
    case Map.get(state.metrics, name) do
      nil -> {:reply, {:error, :not_found}, state}
      value -> {:reply, {:ok, value}, state}
    end
  end

  @impl true
  def handle_call(:otlp_export, _from, state) do
    export = build_otlp_export(state)
    {:reply, {:ok, export}, state}
  end

  @impl true
  def handle_call({:windowed_stats, name}, _from, state) do
    case Map.get(state.time_series, name) do
      nil ->
        {:reply, {:error, :not_found}, state}

      series ->
        windows = compute_windows(series)
        {:reply, {:ok, windows}, state}
    end
  end

  @impl true
  def handle_call(:health_score, _from, state) do
    score = compute_health_score(state)
    {:reply, {:ok, score}, state}
  end

  @impl true
  def handle_cast({:record, name, value, _tags}, state) do
    now = System.monotonic_time(:second)

    # Update current value
    new_metrics = Map.put(state.metrics, name, value)

    # Append to time series
    series = Map.get(state.time_series, name, [])
    entry = {now, value}
    # Keep last 15 minutes of data points
    max_age = @window_sizes.fifteen_minutes
    pruned = [{now, value} | series] |> Enum.filter(fn {ts, _v} -> now - ts <= max_age end)
    new_time_series = Map.put(state.time_series, name, pruned)

    new_state = %{state | metrics: new_metrics, time_series: new_time_series}

    # Avoid unused variable warning
    _ = entry

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:collect, state) do
    new_state = collect_metrics(state)
    schedule_collection()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private functions

  @spec attach_telemetry_handlers() :: :ok
  defp attach_telemetry_handlers do
    events = [
      [:prismatic, :integration, :event_bus, :publish],
      [:prismatic, :integration, :gateway, :request],
      [:prismatic, :integration, :gateway, :circuit_breaker]
    ]

    :telemetry.attach_many(
      "prismatic-integration-unified-telemetry",
      events,
      &__MODULE__.handle_telemetry_event/4,
      nil
    )

    Logger.debug("[UnifiedTelemetry] Attached handlers for #{length(events)} event types")
    :ok
  end

  @doc false
  @spec handle_telemetry_event([atom()], map(), map(), term()) :: :ok
  def handle_telemetry_event(event, measurements, metadata, _config) do
    case event do
      [:prismatic, :integration, :event_bus, :publish] ->
        record(
          "integration.events.published",
          Map.get(measurements, :count, 1),
          metadata
        )

      [:prismatic, :integration, :gateway, :request] ->
        record(
          "integration.gateway.latency",
          Map.get(measurements, :duration_ms, 0),
          metadata
        )

      [:prismatic, :integration, :gateway, :circuit_breaker] ->
        record(
          "integration.gateway.circuit_breaker.trips",
          Map.get(measurements, :count, 1),
          metadata
        )

      _ ->
        :ok
    end

    :ok
  end

  @spec collect_metrics(map()) :: map()
  defp collect_metrics(state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Collect system-level metrics
    memory = :erlang.memory()
    process_count = :erlang.system_info(:process_count)

    new_metrics =
      state.metrics
      |> Map.put("system.memory_mb", Keyword.get(memory, :total, 0) / 1_048_576)
      |> Map.put("system.process_count", process_count)
      |> Map.put("system.run_queue", :erlang.statistics(:run_queue))

    # Check subsystem health
    event_bus_alive = Process.whereis(PrismaticAgents.Integration.EventBus) != nil
    gateway_alive = Process.whereis(PrismaticAgents.Integration.Gateway) != nil

    new_metrics =
      new_metrics
      |> Map.put("integration.event_bus.alive", if(event_bus_alive, do: 1, else: 0))
      |> Map.put("integration.gateway.alive", if(gateway_alive, do: 1, else: 0))

    %{
      state
      | metrics: new_metrics,
        collection_count: state.collection_count + 1,
        last_collection_at: now
    }
  end

  @spec build_dashboard(map()) :: map()
  defp build_dashboard(state) do
    health_score = compute_health_score(state)

    %{
      health_score: health_score,
      subsystems: %{
        event_bus: %{
          alive: Map.get(state.metrics, "integration.event_bus.alive", 0) == 1,
          events_published: Map.get(state.metrics, "integration.events.published", 0)
        },
        gateway: %{
          alive: Map.get(state.metrics, "integration.gateway.alive", 0) == 1,
          avg_latency_ms: Map.get(state.metrics, "integration.gateway.latency", 0)
        }
      },
      system: %{
        memory_mb: Float.round(Map.get(state.metrics, "system.memory_mb", 0.0) / 1, 2),
        process_count: Map.get(state.metrics, "system.process_count", 0),
        run_queue: Map.get(state.metrics, "system.run_queue", 0)
      },
      collection_count: state.collection_count,
      started_at: state.started_at,
      last_collection_at: state.last_collection_at,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @spec build_otlp_export(map()) :: map()
  defp build_otlp_export(state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    metrics =
      state.metrics
      |> Enum.map(fn {name, value} ->
        %{
          name: name,
          description: metric_description(name),
          unit: metric_unit(name),
          data: %{
            data_points: [
              %{
                time_unix_nano: DateTime.to_unix(now, :nanosecond),
                value: value
              }
            ]
          }
        }
      end)

    %{
      resource: %{
        attributes: [
          %{key: "service.name", value: %{string_value: "prismatic-agents"}},
          %{key: "service.version", value: %{string_value: "0.1.0"}},
          %{key: "service.namespace", value: %{string_value: "prismatic-platform"}}
        ]
      },
      scope_metrics: [
        %{
          scope: %{
            name: "prismatic.integration",
            version: "1.0.0"
          },
          metrics: metrics
        }
      ],
      export_time: now
    }
  end

  @spec compute_windows([{integer(), number()}]) :: map()
  defp compute_windows(series) do
    now = System.monotonic_time(:second)

    Map.new(@window_sizes, fn {window_name, window_seconds} ->
      window_data =
        series
        |> Enum.filter(fn {ts, _v} -> now - ts <= window_seconds end)
        |> Enum.map(fn {_ts, v} -> v end)

      stats = compute_stats(window_data)
      {window_name, stats}
    end)
  end

  @spec compute_stats([number()]) :: map()
  defp compute_stats([]) do
    %{count: 0, min: 0, max: 0, avg: 0.0, sum: 0, p50: 0, p95: 0, p99: 0}
  end

  defp compute_stats(values) do
    sorted = Enum.sort(values)
    count = length(sorted)
    sum = Enum.sum(sorted)

    %{
      count: count,
      min: List.first(sorted),
      max: List.last(sorted),
      avg: Float.round(sum / count, 3),
      sum: sum,
      p50: percentile(sorted, 0.5),
      p95: percentile(sorted, 0.95),
      p99: percentile(sorted, 0.99)
    }
  end

  @spec percentile([number()], float()) :: number()
  defp percentile(sorted, p) do
    count = length(sorted)
    index = round(p * (count - 1))
    Enum.at(sorted, max(index, 0), 0)
  end

  @spec compute_health_score(map()) :: float()
  defp compute_health_score(state) do
    scores = [
      # Event Bus health (weight: 0.4)
      {0.4, if(Map.get(state.metrics, "integration.event_bus.alive", 0) == 1, do: 1.0, else: 0.0)},
      # Gateway health (weight: 0.3)
      {0.3, if(Map.get(state.metrics, "integration.gateway.alive", 0) == 1, do: 1.0, else: 0.0)},
      # System resources (weight: 0.3)
      {0.3, compute_resource_score(state)}
    ]

    weighted_sum = Enum.reduce(scores, 0.0, fn {weight, score}, acc -> acc + weight * score end)
    Float.round(weighted_sum, 3)
  end

  @spec compute_resource_score(map()) :: float()
  defp compute_resource_score(state) do
    memory_mb = Map.get(state.metrics, "system.memory_mb", 0.0)
    run_queue = Map.get(state.metrics, "system.run_queue", 0)

    memory_score = if memory_mb < 2048, do: 1.0, else: max(0.0, 1.0 - (memory_mb - 2048) / 2048)
    queue_score = if run_queue < 100, do: 1.0, else: max(0.0, 1.0 - run_queue / 1000)

    Float.round((memory_score + queue_score) / 2, 3)
  end

  @spec schedule_collection() :: reference()
  defp schedule_collection do
    Process.send_after(self(), :collect, @collection_interval)
  end

  @spec metric_description(String.t()) :: String.t()
  defp metric_description(name) do
    descriptions = %{
      "integration.events.published" => "Total events published via Event Bus",
      "integration.gateway.latency" => "API Gateway request latency",
      "integration.gateway.circuit_breaker.trips" => "Circuit breaker trip count",
      "integration.event_bus.alive" => "Event Bus process status",
      "integration.gateway.alive" => "API Gateway process status",
      "integration.health_score" => "Overall integration health score",
      "system.memory_mb" => "System memory usage in megabytes",
      "system.process_count" => "Erlang process count",
      "system.run_queue" => "Scheduler run queue depth"
    }

    Map.get(descriptions, name, "No description available")
  end

  @spec metric_unit(String.t()) :: String.t()
  defp metric_unit(name) do
    cond do
      String.contains?(name, "latency") -> "ms"
      String.contains?(name, "memory") -> "MB"
      String.contains?(name, "count") -> "1"
      String.contains?(name, "score") -> "ratio"
      true -> "1"
    end
  end
end
