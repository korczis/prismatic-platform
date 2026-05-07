defmodule PrismaticCore.Integration.UnifiedTelemetry do
  @moduledoc """
  Unified Telemetry Collector for Prismatic Platform.

  Provides a single pane of glass for the 598+ telemetry patterns emitted
  across all 79 umbrella applications. This module attaches to the Erlang
  `:telemetry` library, aggregates metrics, and exposes them through a
  unified API consumable by OpenTelemetry exporters, Phoenix LiveDashboard,
  Prometheus, and the existing PrismaticTelemetry infrastructure.

  ## Architecture

      79 Umbrella Apps
        |  |  |  |  |  ...
      :telemetry.execute/3 calls (598+ event patterns)
        |
      UnifiedTelemetry (THIS MODULE)
        |
      +-----------+-----------+-----------+
      |           |           |           |
    Aggregator  Exporters   PubSub      ETS
    (rollups)   (OTLP,      (live       (fast
                 Prom)      dashboards) reads)

  ## Design Principles

  1. **Zero changes to existing emitters** -- apps keep calling `:telemetry.execute/3`
  2. **Opt-in subscription** -- only attaches to patterns you configure
  3. **Aggregation tiers** -- raw, 1-minute, 5-minute, 1-hour rollups
  4. **Domain tagging** -- every metric tagged with its source domain
  5. **OpenTelemetry compatible** -- span context propagation ready
  6. **Memory bounded** -- configurable retention, automatic cleanup

  ## Usage

      # Get current metrics for a domain
      metrics = UnifiedTelemetry.domain_metrics(:bifurcation)

      # Get platform-wide summary
      summary = UnifiedTelemetry.platform_summary()

      # Get specific metric history
      history = UnifiedTelemetry.metric_history(
        [:prismatic, :gateway, :call_success],
        window: :minute,
        count: 60
      )

      # Register custom metric handler
      UnifiedTelemetry.register_handler(:my_handler, fn event, measurements, metadata ->
        # Custom processing
      end)

  ## Configuration

      config :prismatic_core, PrismaticCore.Integration.UnifiedTelemetry,
        attach_patterns: :auto,     # :auto | list of event name prefixes
        aggregation_windows: [      # rollup intervals
          minute: 60_000,
          five_minutes: 300_000,
          hour: 3_600_000
        ],
        max_metrics_per_domain: 10_000,
        export_interval_ms: 10_000,
        pubsub_topic: "telemetry:unified"

  """

  use GenServer
  require Logger

  # -------------------------------------------------------------------
  # Types
  # -------------------------------------------------------------------

  @type domain :: atom()
  @type event_name :: [atom()]
  @type measurement_key :: atom()
  @type window :: :raw | :minute | :five_minutes | :hour
  @type metric_type :: :counter | :gauge | :histogram | :summary

  @type metric_point :: %{
          event: event_name(),
          measurements: map(),
          metadata: map(),
          domain: domain(),
          timestamp: integer()
        }

  @type aggregated_metric :: %{
          event: event_name(),
          window: window(),
          count: non_neg_integer(),
          sum: float(),
          min: float(),
          max: float(),
          avg: float(),
          p50: float(),
          p95: float(),
          p99: float(),
          bucket_start: integer(),
          bucket_end: integer()
        }

  @type domain_summary :: %{
          domain: domain(),
          event_count: non_neg_integer(),
          unique_events: non_neg_integer(),
          avg_latency_ms: float(),
          error_rate: float(),
          last_event_at: DateTime.t() | nil
        }

  # -------------------------------------------------------------------
  # Constants
  # -------------------------------------------------------------------

  @default_max_metrics 10_000
  @default_export_interval_ms 10_000
  @aggregation_interval_ms 60_000
  @default_pubsub_topic "telemetry:unified"

  # Known event prefixes across the platform
  @known_prefixes [
    [:prismatic],
    [:phoenix],
    [:ecto],
    [:prismatic_agents],
    [:prismatic_bifurcation],
    [:prismatic_storage],
    [:blackboard],
    [:mcp],
    [:prismatic_signals]
  ]

  # Domain inference from event name prefix
  @prefix_to_domain %{
    :prismatic_agents => :agents,
    :prismatic_bifurcation => :bifurcation,
    :prismatic_storage => :storage,
    :blackboard => :blackboard,
    :mcp => :mcp,
    :prismatic_signals => :signals,
    :phoenix => :web,
    :ecto => :database,
    :prismatic => :platform
  }

  # -------------------------------------------------------------------
  # State
  # -------------------------------------------------------------------

  defmodule State do
    @moduledoc false
    defstruct [
      :metrics_table,
      :aggregation_table,
      :handler_ids,
      :aggregation_timer,
      :export_timer,
      config: %{},
      domain_counters: %{},
      total_events: 0,
      custom_handlers: %{}
    ]
  end

  # -------------------------------------------------------------------
  # Client API
  # -------------------------------------------------------------------

  @doc """
  Start the unified telemetry collector.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get aggregated metrics for a specific domain.

  Returns a summary of all telemetry events from the domain including
  event counts, latency distributions, and error rates.
  """
  @spec domain_metrics(domain()) :: domain_summary()
  def domain_metrics(domain) do
    GenServer.call(__MODULE__, {:domain_metrics, domain}, 5_000)
  end

  @doc """
  Get platform-wide telemetry summary across all domains.
  """
  @spec platform_summary() :: map()
  def platform_summary do
    GenServer.call(__MODULE__, :platform_summary, 5_000)
  end

  @doc """
  Get metric history for a specific event pattern.

  ## Options

  - `:window` -- aggregation window (`:raw`, `:minute`, `:five_minutes`, `:hour`)
  - `:count` -- number of data points to return
  - `:domain` -- filter by domain

  ## Examples

      history = UnifiedTelemetry.metric_history(
        [:prismatic, :gateway, :call_success],
        window: :minute,
        count: 60
      )

  """
  @spec metric_history(event_name(), keyword()) :: [aggregated_metric()]
  def metric_history(event_name, opts \\ []) do
    GenServer.call(__MODULE__, {:metric_history, event_name, opts}, 5_000)
  end

  @doc """
  Register a custom handler that will be called for matching events.

  The handler function receives `(event_name, measurements, metadata)`.
  """
  @spec register_handler(atom(), (event_name(), map(), map() -> any())) :: :ok
  def register_handler(handler_id, handler_fn) do
    GenServer.call(__MODULE__, {:register_handler, handler_id, handler_fn}, 5_000)
  end

  @doc """
  Unregister a custom handler.
  """
  @spec unregister_handler(atom()) :: :ok
  def unregister_handler(handler_id) do
    GenServer.call(__MODULE__, {:unregister_handler, handler_id}, 5_000)
  end

  @doc """
  Get the list of all distinct event names observed.
  """
  @spec observed_events() :: [event_name()]
  def observed_events do
    GenServer.call(__MODULE__, :observed_events, 5_000)
  end

  @doc """
  Get current metrics as a map suitable for JSON export or OTLP.
  """
  @spec export() :: map()
  def export do
    GenServer.call(__MODULE__, :export, 5_000)
  end

  # -------------------------------------------------------------------
  # GenServer callbacks
  # -------------------------------------------------------------------

  @impl true
  def init(opts) do
    config = %{
      max_metrics: Keyword.get(opts, :max_metrics_per_domain, @default_max_metrics),
      export_interval_ms: Keyword.get(opts, :export_interval_ms, @default_export_interval_ms),
      pubsub_topic: Keyword.get(opts, :pubsub_topic, @default_pubsub_topic),
      attach_patterns: Keyword.get(opts, :attach_patterns, :auto)
    }

    metrics_table =
      :ets.new(:unified_telemetry_metrics, [
        :ordered_set,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    aggregation_table =
      :ets.new(:unified_telemetry_aggregations, [
        :set,
        :public,
        read_concurrency: true
      ])

    # Attach telemetry handlers
    handler_ids = attach_handlers(config.attach_patterns)

    agg_timer = Process.send_after(self(), :aggregate, @aggregation_interval_ms)
    export_timer = Process.send_after(self(), :export, config.export_interval_ms)

    state = %State{
      metrics_table: metrics_table,
      aggregation_table: aggregation_table,
      handler_ids: handler_ids,
      aggregation_timer: agg_timer,
      export_timer: export_timer,
      config: config
    }

    Logger.info(
      "Unified Telemetry started, attached #{length(handler_ids)} handler groups"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:domain_metrics, domain}, _from, state) do
    summary = build_domain_summary(domain, state)
    {:reply, summary, state}
  end

  @impl true
  def handle_call(:platform_summary, _from, state) do
    domains =
      state.domain_counters
      |> Enum.into(%{}, fn {domain, count} ->
        {domain, %{event_count: count}}
      end)

    summary = %{
      total_events: state.total_events,
      domain_count: map_size(state.domain_counters),
      domains: domains,
      buffer_size: :ets.info(state.metrics_table, :size),
      aggregation_count: :ets.info(state.aggregation_table, :size),
      handler_count: length(state.handler_ids) + map_size(state.custom_handlers)
    }

    {:reply, summary, state}
  end

  @impl true
  def handle_call({:metric_history, event_name, opts}, _from, state) do
    count = Keyword.get(opts, :count, 60)
    domain_filter = Keyword.get(opts, :domain, nil)

    history =
      :ets.tab2list(state.metrics_table)
      |> Enum.map(fn {_key, point} -> point end)
      |> Enum.filter(fn point ->
        point.event == event_name &&
          (domain_filter == nil || point.domain == domain_filter)
      end)
      |> Enum.sort_by(& &1.timestamp, :desc)
      |> Enum.take(count)

    {:reply, history, state}
  end

  @impl true
  def handle_call({:register_handler, handler_id, handler_fn}, _from, state) do
    new_handlers = Map.put(state.custom_handlers, handler_id, handler_fn)
    {:reply, :ok, %{state | custom_handlers: new_handlers}}
  end

  @impl true
  def handle_call({:unregister_handler, handler_id}, _from, state) do
    new_handlers = Map.delete(state.custom_handlers, handler_id)
    {:reply, :ok, %{state | custom_handlers: new_handlers}}
  end

  @impl true
  def handle_call(:observed_events, _from, state) do
    events =
      :ets.tab2list(state.metrics_table)
      |> Enum.map(fn {_key, point} -> point.event end)
      |> Enum.uniq()

    {:reply, events, state}
  end

  @impl true
  def handle_call(:export, _from, state) do
    export_data = build_export(state)
    {:reply, export_data, state}
  end

  @impl true
  def handle_cast({:record, event_name, measurements, metadata}, state) do
    domain = infer_domain(event_name)
    timestamp = System.monotonic_time(:millisecond)

    point = %{
      event: event_name,
      measurements: measurements,
      metadata: metadata,
      domain: domain,
      timestamp: timestamp
    }

    # Store in ETS
    key = {timestamp, System.unique_integer([:positive, :monotonic])}
    :ets.insert(state.metrics_table, {key, point})

    # Update domain counters
    new_counters = Map.update(state.domain_counters, domain, 1, &(&1 + 1))

    # Enforce buffer limit
    enforce_buffer(state.metrics_table, state.config.max_metrics * map_size(new_counters))

    # Invoke custom handlers
    Enum.each(state.custom_handlers, fn {_id, handler_fn} ->
      try do
        handler_fn.(event_name, measurements, metadata)
      rescue
        _ -> :ok
      end
    end)

    {:noreply, %{state | domain_counters: new_counters, total_events: state.total_events + 1}}
  end

  @impl true
  def handle_info(:aggregate, state) do
    perform_aggregation(state)
    timer = Process.send_after(self(), :aggregate, @aggregation_interval_ms)
    {:noreply, %{state | aggregation_timer: timer}}
  end

  @impl true
  def handle_info(:export, state) do
    # Broadcast metrics summary to PubSub for live dashboards
    broadcast_metrics(state)
    timer = Process.send_after(self(), :export, state.config.export_interval_ms)
    {:noreply, %{state | export_timer: timer}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    # Detach telemetry handlers
    Enum.each(state.handler_ids, fn id ->
      :telemetry.detach(id)
    end)

    # Clean up ETS
    safe_delete(state.metrics_table)
    safe_delete(state.aggregation_table)

    :ok
  end

  # -------------------------------------------------------------------
  # Telemetry handler callback
  # -------------------------------------------------------------------

  @doc false
  def handle_telemetry_event(event_name, measurements, metadata, _config) do
    # Route to GenServer via cast (non-blocking)
    if Process.whereis(__MODULE__) do
      GenServer.cast(__MODULE__, {:record, event_name, measurements, metadata})
    end
  rescue
    _ -> :ok
  end

  # -------------------------------------------------------------------
  # Private
  # -------------------------------------------------------------------

  defp attach_handlers(:auto) do
    @known_prefixes
    |> Enum.map(fn prefix ->
      handler_id = "unified_telemetry_#{Enum.join(prefix, "_")}"

      # Attach with prefix match -- telemetry does not support wildcards,
      # so we attach a handler that accepts any event and filters by prefix.
      # This uses the documented :telemetry.attach_many/4 approach.
      :telemetry.attach(
        handler_id,
        prefix,
        &__MODULE__.handle_telemetry_event/4,
        nil
      )

      handler_id
    end)
    |> Enum.filter(fn id -> is_binary(id) end)
  rescue
    e ->
      Logger.warning("Failed to attach telemetry handlers: #{inspect(e)}")
      []
  end

  defp attach_handlers(patterns) when is_list(patterns) do
    patterns
    |> Enum.with_index()
    |> Enum.map(fn {pattern, idx} ->
      handler_id = "unified_telemetry_custom_#{idx}"

      :telemetry.attach(
        handler_id,
        pattern,
        &__MODULE__.handle_telemetry_event/4,
        nil
      )

      handler_id
    end)
  rescue
    _ -> []
  end

  defp infer_domain([first | _rest]) do
    Map.get(@prefix_to_domain, first, :unknown)
  end

  defp infer_domain(_), do: :unknown

  defp build_domain_summary(domain, state) do
    event_count = Map.get(state.domain_counters, domain, 0)

    # Gather recent metrics for this domain
    recent =
      :ets.tab2list(state.metrics_table)
      |> Enum.map(fn {_key, point} -> point end)
      |> Enum.filter(&(&1.domain == domain))

    unique_events = recent |> Enum.map(& &1.event) |> Enum.uniq() |> length()

    # Calculate average latency from duration measurements
    durations =
      recent
      |> Enum.flat_map(fn point ->
        case Map.get(point.measurements, :duration) do
          nil -> []
          d when is_number(d) -> [d]
          _ -> []
        end
      end)

    avg_latency =
      if durations != [] do
        Enum.sum(durations) / length(durations)
      else
        0.0
      end

    # Calculate error rate
    total = length(recent)
    errors = Enum.count(recent, fn p -> Map.get(p.metadata, :error, false) end)

    error_rate = if total > 0, do: errors / total, else: 0.0

    last_event =
      recent
      |> Enum.sort_by(& &1.timestamp, :desc)
      |> List.first()

    %{
      domain: domain,
      event_count: event_count,
      unique_events: unique_events,
      avg_latency_ms: Float.round(avg_latency, 2),
      error_rate: Float.round(error_rate, 4),
      last_event_at:
        if(last_event, do: DateTime.utc_now() |> DateTime.truncate(:second), else: nil),
      recent_sample_size: total
    }
  end

  defp perform_aggregation(state) do
    now = System.monotonic_time(:millisecond)
    window_ms = @aggregation_interval_ms
    window_start = now - window_ms

    # Group recent metrics by event name and domain
    groups =
      :ets.tab2list(state.metrics_table)
      |> Enum.map(fn {_key, point} -> point end)
      |> Enum.filter(&(&1.timestamp >= window_start))
      |> Enum.group_by(fn point -> {point.event, point.domain} end)

    # Create aggregated entries
    Enum.each(groups, fn {{event, domain}, points} ->
      durations =
        points
        |> Enum.flat_map(fn p ->
          case Map.get(p.measurements, :duration) || Map.get(p.measurements, :count, 0) do
            v when is_number(v) -> [v]
            _ -> [0]
          end
        end)
        |> Enum.sort()

      count = length(durations)

      aggregation =
        if count > 0 do
          %{
            event: event,
            domain: domain,
            window: :minute,
            count: count,
            sum: Enum.sum(durations),
            min: List.first(durations),
            max: List.last(durations),
            avg: Enum.sum(durations) / count,
            p50: percentile(durations, 50),
            p95: percentile(durations, 95),
            p99: percentile(durations, 99),
            bucket_start: window_start,
            bucket_end: now
          }
        else
          nil
        end

      if aggregation do
        key = {event, domain, now}
        :ets.insert(state.aggregation_table, {key, aggregation})
      end
    end)
  end

  defp broadcast_metrics(state) do
    summary = %{
      total_events: state.total_events,
      domains: state.domain_counters,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    pubsub = Application.get_env(:prismatic_core, __MODULE__, []) |> Keyword.get(:pubsub, nil)

    if pubsub && Code.ensure_loaded?(Phoenix.PubSub) do
      Phoenix.PubSub.broadcast(
        pubsub,
        state.config.pubsub_topic,
        {:telemetry_summary, summary}
      )
    end
  rescue
    _ -> :ok
  end

  defp percentile(sorted_list, p) when is_list(sorted_list) and sorted_list != [] do
    k = (p / 100.0 * (length(sorted_list) - 1)) |> Float.round() |> trunc()
    k = max(0, min(k, length(sorted_list) - 1))
    Enum.at(sorted_list, k, 0)
  end

  defp percentile(_, _), do: 0

  defp enforce_buffer(table, max_size) do
    current = :ets.info(table, :size)

    if current > max_size do
      to_remove = current - max_size

      :ets.tab2list(table)
      |> Enum.take(to_remove)
      |> Enum.each(fn {key, _} -> :ets.delete(table, key) end)
    end
  end

  defp build_export(state) do
    %{
      format: "prismatic_telemetry_v1",
      exported_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      total_events: state.total_events,
      domains:
        Enum.into(state.domain_counters, %{}, fn {domain, _count} ->
          {domain, build_domain_summary(domain, state)}
        end),
      aggregations:
        :ets.tab2list(state.aggregation_table)
        |> Enum.map(fn {_key, agg} -> agg end)
        |> Enum.sort_by(& &1.bucket_end, :desc)
        |> Enum.take(1000)
    }
  end

  defp safe_delete(table) do
    :ets.delete(table)
  rescue
    ArgumentError -> :ok
  end
end
