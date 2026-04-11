defmodule PrismaticCrisisIntelligence.MetricsCollector do
  @moduledoc """
  Collects and aggregates metrics from all Crisis Intelligence Pipeline components.

  The MetricsCollector is a GenServer-based metrics aggregation engine that provides
  real-time monitoring data, performance tracking, and SLA compliance reporting for
  the entire Crisis Intelligence Pipeline. It acts as the central telemetry hub for
  all 16 pipeline subsystems, capturing both time-series metric entries and monotonic
  counters in a single unified process.

  ## Architecture

  The collector maintains two distinct data structures in its state:

    * **Metrics** - Time-series entries keyed by metric name. Each entry contains a
      numeric value, arbitrary tags for dimensional filtering, and a UTC timestamp.
      Entries are stored in reverse-chronological order (newest first) and are
      automatically bounded to `1000` entries per metric name to prevent
      unbounded memory growth.

    * **Counters** - Monotonically increasing counters keyed by name. Used for
      tracking cumulative event counts such as total alerts dispatched, feeds
      processed, or scenarios evaluated.

  ## Design Rationale

  The collector uses `GenServer.cast/2` for recording metrics and incrementing
  counters to avoid back-pressure on pipeline components. Reads (`get_metric/2`,
  `get_summary/1`, `get_status/1`) use synchronous `GenServer.call/2` to guarantee
  consistent point-in-time snapshots.

  ## Usage Examples

      # Start the collector (typically done by the supervision tree)
      {:ok, pid} = PrismaticCrisisIntelligence.MetricsCollector.start_link()

      # Record a latency measurement with dimensional tags
      MetricsCollector.record("feed_aggregator.latency_ms", 42.5, %{
        source: "reuters",
        region: "eu-west"
      })

      # Increment an event counter
      MetricsCollector.increment("alerts_dispatched")
      MetricsCollector.increment("feeds_processed", 5)

      # Retrieve aggregated summary (min/max/avg/count per metric + all counters)
      {:ok, summary} = MetricsCollector.get_summary()

      # Retrieve raw entries for a specific metric
      {:ok, entries} = MetricsCollector.get_metric("feed_aggregator.latency_ms")

      # Check collector operational status
      {:ok, status} = MetricsCollector.get_status()

  ## Integration Patterns

  The MetricsCollector integrates with the broader platform through:

    * **Telemetry** - Emits `[:prismatic, :crisis_intelligence, :metrics_collector, :started]`
      on startup for external monitoring systems to detect process lifecycle events.
    * **HealthMonitor** - The `PrismaticCrisisIntelligence.HealthMonitor` tracks this
      collector as one of its 16 monitored components, checking process liveness.
    * **Dashboard** - Pipeline dashboards query `get_summary/1` for real-time KPI display
      and `get_metric/2` for time-series chart rendering.

  ## Performance Characteristics

    * Recording metrics and incrementing counters are O(1) cast operations (fire-and-forget).
    * Summary aggregation is O(n) where n is total entries across all metric names.
    * Memory is bounded: maximum `1000` entries per metric name, oldest evicted first.
    * All timestamps use `DateTime.utc_now()` for consistency across distributed nodes.

  ## Configuration

  The collector accepts the following options via `start_link/1`:

    * `:name` - Process registration name. Defaults to `#{inspect(__MODULE__)}`.

  ## Metric Types

  Common metric names used across the pipeline:

    * `"feed_aggregator.latency_ms"` - Feed processing latency
    * `"threat_correlator.correlation_score"` - Threat correlation confidence
    * `"crisis_predictor.prediction_confidence"` - Crisis prediction confidence
    * `"scenario_generator.generation_time_ms"` - Scenario generation duration
    * `"alert_dispatcher.delivery_time_ms"` - Alert delivery latency

  ## Related Modules

    * `PrismaticCrisisIntelligence.HealthMonitor` - Component health tracking
    * `PrismaticCrisisIntelligence.AlertDispatcher` - Alert delivery system
    * `PrismaticCrisisIntelligence.IntelligenceStream` - Primary data pipeline
  """

  use GenServer

  require Logger

  @max_entries 1000

  @type metric_entry :: %{
          name: String.t(),
          value: number(),
          tags: map(),
          timestamp: DateTime.t()
        }

  @type state :: %{
          metrics: %{String.t() => list(metric_entry())},
          counters: %{String.t() => non_neg_integer()},
          max_entries_per_metric: non_neg_integer(),
          started_at: DateTime.t()
        }

  # Client API

  @doc """
  Starts the MetricsCollector GenServer and links it to the calling process.

  ## Parameters

    * `opts` - Keyword list of options:
      * `:name` - Process registration name. Defaults to `#{inspect(__MODULE__)}`.

  ## Return Values

    * `{:ok, pid}` - The collector started successfully.
    * `{:error, {:already_started, pid}}` - A collector with this name is already running.
    * `{:error, reason}` - Startup failed for another reason.

  ## Examples

      # Start with default name
      {:ok, pid} = MetricsCollector.start_link()

      # Start with custom name for isolated testing
      {:ok, pid} = MetricsCollector.start_link(name: :test_metrics)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Records a time-series metric entry with an associated numeric value and optional tags.

  This is an asynchronous cast operation that returns immediately without waiting
  for the entry to be stored. Entries are prepended to the metric's history list
  and automatically bounded to prevent unbounded memory growth.

  ## Parameters

    * `server` - The GenServer reference. Defaults to `#{inspect(__MODULE__)}`.
    * `name` - Metric name string (e.g., `"feed_aggregator.latency_ms"`).
    * `value` - Numeric measurement value (integer or float).
    * `tags` - Map of dimensional tags for filtering (e.g., `%{source: "reuters"}`).

  ## Return Values

    * `:ok` - Always returns `:ok` since this is a cast (fire-and-forget).

  ## Examples

      # Record a latency measurement
      :ok = MetricsCollector.record("feed_aggregator.latency_ms", 42.5)

      # Record with dimensional tags
      :ok = MetricsCollector.record("threat_correlator.score", 0.87, %{
        threat_type: "cyber",
        severity: "high"
      })

      # Record to a named server
      :ok = MetricsCollector.record(:my_collector, "custom.metric", 100, %{})
  """
  @spec record(GenServer.server(), String.t(), number(), map()) :: :ok
  def record(server \\ __MODULE__, name, value, tags \\ %{}) do
    GenServer.cast(server, {:record, name, value, tags})
  end

  @doc """
  Increments a monotonic counter by the given amount.

  Counters are separate from time-series metrics and represent cumulative event
  counts. They can only increase and are never automatically evicted. This is an
  asynchronous cast that returns immediately.

  ## Parameters

    * `server` - The GenServer reference. Defaults to `#{inspect(__MODULE__)}`.
    * `counter_name` - String identifier for the counter (e.g., `"alerts_dispatched"`).
    * `amount` - Non-negative integer to add. Defaults to `1`.

  ## Return Values

    * `:ok` - Always returns `:ok` since this is a cast (fire-and-forget).

  ## Examples

      # Increment by 1
      :ok = MetricsCollector.increment("alerts_dispatched")

      # Increment by arbitrary amount
      :ok = MetricsCollector.increment("feeds_processed", 5)

      # Increment on a named server
      :ok = MetricsCollector.increment(:my_collector, "events", 10)
  """
  @spec increment(GenServer.server(), String.t(), non_neg_integer()) :: :ok
  def increment(server \\ __MODULE__, counter_name, amount \\ 1) do
    GenServer.cast(server, {:increment, counter_name, amount})
  end

  @doc """
  Retrieves the raw time-series entries for a specific metric name.

  Returns a list of metric entries in reverse-chronological order (newest first),
  bounded to the maximum entries limit. If no entries exist for the given name,
  returns an empty list.

  ## Parameters

    * `server` - The GenServer reference. Defaults to `#{inspect(__MODULE__)}`.
    * `name` - The metric name string to look up.

  ## Return Values

    * `{:ok, entries}` - List of `t:metric_entry/0` maps, each containing
      `:name`, `:value`, `:tags`, and `:timestamp` fields.

  ## Examples

      {:ok, entries} = MetricsCollector.get_metric("feed_aggregator.latency_ms")
      # => {:ok, [%{name: "feed_aggregator.latency_ms", value: 42.5, tags: %{}, timestamp: ~U[...]}]}

      # Unknown metric returns empty list
      {:ok, []} = MetricsCollector.get_metric("nonexistent.metric")
  """
  @spec get_metric(GenServer.server(), String.t()) :: {:ok, list(metric_entry())}
  def get_metric(server \\ __MODULE__, name) do
    GenServer.call(server, {:get_metric, name}, 15_000)
  end

  @doc """
  Returns an aggregated summary of all metrics and counters.

  Computes statistical aggregates (count, min, max, avg) for each metric name
  and includes the current value of all counters. This is a synchronous call
  that provides a consistent point-in-time snapshot.

  ## Parameters

    * `server` - The GenServer reference. Defaults to `#{inspect(__MODULE__)}`.

  ## Return Values

    * `{:ok, summary}` - A map with two keys:
      * `:metrics` - Map of metric name to `%{count: integer, min: number, max: number, avg: float}`.
      * `:counters` - Map of counter name to current integer value.

  ## Examples

      {:ok, summary} = MetricsCollector.get_summary()
      # => {:ok, %{
      #   metrics: %{
      #     "feed_aggregator.latency_ms" => %{count: 150, min: 12.0, max: 250.0, avg: 45.321}
      #   },
      #   counters: %{
      #     "alerts_dispatched" => 42,
      #     "feeds_processed" => 1350
      #   }
      # }}
  """
  @spec get_summary(GenServer.server()) :: {:ok, map()}
  def get_summary(server \\ __MODULE__) do
    GenServer.call(server, :get_summary, 15_000)
  end

  @doc """
  Returns the operational status of the MetricsCollector process.

  Provides metadata about the collector itself rather than the metrics it holds.
  Useful for health monitoring and operational dashboards to verify the collector
  is running and to inspect its capacity utilization.

  ## Parameters

    * `server` - The GenServer reference. Defaults to `#{inspect(__MODULE__)}`.

  ## Return Values

    * `{:ok, status}` - A map with:
      * `:metric_types` - Number of distinct metric names being tracked.
      * `:total_entries` - Total number of time-series entries across all metrics.
      * `:counter_types` - Number of distinct counters being tracked.
      * `:uptime_seconds` - Seconds since the collector was started.

  ## Examples

      {:ok, status} = MetricsCollector.get_status()
      # => {:ok, %{metric_types: 5, total_entries: 2340, counter_types: 3, uptime_seconds: 3600}}
  """
  @spec get_status(GenServer.server()) :: {:ok, map()}
  def get_status(server \\ __MODULE__) do
    GenServer.call(server, :get_status, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("MetricsCollector started")

    :telemetry.execute(
      [:prismatic, :crisis_intelligence, :metrics_collector, :started],
      %{system_time: System.system_time()},
      %{}
    )

    state = %{
      metrics: %{},
      counters: %{},
      max_entries_per_metric: @max_entries,
      started_at: DateTime.utc_now()
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:get_metric, name}, _from, state) do
    entries = Map.get(state.metrics, name, [])
    {:reply, {:ok, entries}, state}
  end

  def handle_call(:get_summary, _from, state) do
    summary =
      state.metrics
      |> Enum.map(fn {name, entries} ->
        values = Enum.map(entries, & &1.value)

        {name,
         %{
           count: length(values),
           min: Enum.min(values, fn -> 0 end),
           max: Enum.max(values, fn -> 0 end),
           avg: if(values != [], do: Float.round(Enum.sum(values) / length(values), 3), else: 0)
         }}
      end)
      |> Map.new()

    {:reply, {:ok, %{metrics: summary, counters: state.counters}}, state}
  end

  def handle_call(:get_status, _from, state) do
    status = %{
      metric_types: map_size(state.metrics),
      total_entries: state.metrics |> Map.values() |> Enum.map(&length/1) |> Enum.sum(),
      counter_types: map_size(state.counters),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_cast({:record, name, value, tags}, state) do
    entry = %{
      name: name,
      value: value,
      tags: tags,
      timestamp: DateTime.utc_now()
    }

    existing = Map.get(state.metrics, name, [])
    new_entries = Enum.take([entry | existing], state.max_entries_per_metric)
    new_metrics = Map.put(state.metrics, name, new_entries)

    {:noreply, %{state | metrics: new_metrics}}
  end

  def handle_cast({:increment, counter_name, amount}, state) do
    new_counters = Map.update(state.counters, counter_name, amount, &(&1 + amount))
    {:noreply, %{state | counters: new_counters}}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("MetricsCollector received unexpected message: #{classify_metrics_msg(msg)}")
    {:noreply, state}
  end

  defp classify_metrics_msg(msg) when is_atom(msg), do: Atom.to_string(msg)
  defp classify_metrics_msg(msg) when is_tuple(msg), do: "tuple_arity_#{tuple_size(msg)}"
  defp classify_metrics_msg(_), do: "unknown_msg"
end
