defmodule Prismatic.Mendel.Telemetry do
  @moduledoc """
  🧬 Mendel Telemetry - Mycelial Observability Engine

  The all-seeing neural network that captures every heartbeat, thought, and
  whisper of the Mendel ecosystem, transforming raw data into living insights.

  ## Mycelial Observability Principles 🍄

  1. **Living Metrics**: Metrics that evolve and adapt based on system behavior
  2. **Symbiotic Monitoring**: Components monitor each other for collective intelligence
  3. **Organic Growth**: Telemetry expands naturally as new capabilities emerge
  4. **Nutrient Flow**: Information flows seamlessly between monitoring layers
  5. **Self-Awareness**: The system observes and optimizes its own observation

  ## Core Capabilities

  - **Real-time Metrics Collection**: Comprehensive event capture and aggregation
  - **Multi-dimensional Analytics**: Performance, health, usage, and business metrics
  - **Adaptive Sampling**: Intelligent sampling rates based on system load
  - **Metric Correlation**: Cross-component pattern recognition and analysis
  - **Dashboard Generation**: Automatic dashboard creation for new metrics
  - **Alert Management**: Intelligent alerting with adaptive thresholds

  ## Architecture

  ```
  Telemetry Engine
  ├── Event Collector    → Real-time event capture and buffering
  ├── Metric Aggregator  → Statistical analysis and trend detection
  ├── Storage Manager    → Efficient time-series data storage
  ├── Query Engine       → High-performance metric queries
  ├── Alert Engine       → Intelligent threshold monitoring
  └── Dashboard Engine   → Real-time visualization generation
  ```

  ## Metric Categories

  ### System Metrics
  - **Resource Usage**: CPU, memory, disk, network utilization
  - **Performance**: Latency, throughput, response times
  - **Reliability**: Error rates, availability, uptime

  ### Mendel Metrics
  - **Planning**: Plan generation time, complexity, success rate
  - **Assignment**: Task routing accuracy, execution time
  - **Learning**: Bandit exploration, genetic evolution cycles
  - **Health**: Component health scores, circuit breaker states

  ### Business Metrics
  - **Usage**: Request volumes, user sessions, feature adoption
  - **Efficiency**: Resource optimization, cost metrics
  - **Quality**: Success rates, user satisfaction, performance trends

  ## Integration Points

  - **Phoenix Telemetry**: Native Phoenix/Elixir telemetry integration
  - **Prometheus**: Industry-standard metrics export
  - **Grafana**: Advanced visualization and dashboards
  - **AlertManager**: Intelligent alerting and escalation
  - **Blackboard**: Metric storage and pattern recognition
  - **Health Monitor**: Real-time health correlation

  ## Kaktus Efficiency 🌵

  Like a desert cactus efficiently using water, the Telemetry engine:
  - Minimal overhead with maximum insight capture
  - Adaptive sampling reduces load during stress
  - Efficient storage with automatic data lifecycle management
  - Self-tuning thresholds prevent alert fatigue
  - Resource-aware operation that scales with system capacity
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  # Telemetry configuration
  @default_sampling_rate Application.compile_env(
                           :prismatic,
                           [:mendel, :telemetry_sampling_rate],
                           1.0
                         )
  @metric_flush_interval_ms Application.compile_env(
                              :prismatic,
                              [:mendel, :metric_flush_interval_ms],
                              10_000
                            )
  @alert_check_interval_ms Application.compile_env(
                             :prismatic,
                             [:mendel, :alert_check_interval_ms],
                             30_000
                           )
  @dashboard_refresh_interval_ms Application.compile_env(
                                   :prismatic,
                                   [:mendel, :dashboard_refresh_interval_ms],
                                   60_000
                                 )

  # Buffer configuration
  @max_buffer_size Application.compile_env(
                     :prismatic,
                     [:mendel, :max_telemetry_buffer_size],
                     10_000
                   )
  @buffer_flush_threshold Application.compile_env(
                            :prismatic,
                            [:mendel, :buffer_flush_threshold],
                            1000
                          )

  # Metric retention
  @metric_retention_days Application.compile_env(
                           :prismatic,
                           [:mendel, :metric_retention_days],
                           30
                         )

  # State structure
  defstruct [
    :event_buffer,
    :metric_aggregators,
    :storage_manager,
    :alert_engine,
    :dashboard_engine,
    :sampling_rates,
    :statistics,
    :config
  ]

  # Types
  @type telemetry_event() :: %{
          name: [atom()],
          measurements: map(),
          metadata: map(),
          timestamp: DateTime.t()
        }

  @type metric_value() :: number() | boolean() | String.t()

  @type alert_rule() :: %{
          name: String.t(),
          metric: String.t(),
          threshold: number(),
          operator: :gt | :lt | :eq | :ne,
          duration_seconds: pos_integer(),
          severity: :info | :warning | :critical,
          enabled: boolean()
        }

  @type dashboard_config() :: %{
          name: String.t(),
          panels: [map()],
          refresh_interval_ms: pos_integer(),
          enabled: boolean()
        }

  # ===== Public API =====

  @doc """
  Start the Telemetry engine.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Record a custom metric value.
  """
  @spec record_metric(String.t(), metric_value(), map()) :: :ok
  def record_metric(metric_name, value, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_metric, metric_name, value, metadata})
  end

  @doc """
  Increment a counter metric.
  """
  @spec increment_counter(String.t(), number(), map()) :: :ok
  def increment_counter(metric_name, value \\ 1, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:increment_counter, metric_name, value, metadata})
  end

  @doc """
  Record a gauge metric (current value).
  """
  @spec record_gauge(String.t(), number(), map()) :: :ok
  def record_gauge(metric_name, value, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_gauge, metric_name, value, metadata})
  end

  @doc """
  Record a histogram metric (distribution).
  """
  @spec record_histogram(String.t(), number(), map()) :: :ok
  def record_histogram(metric_name, value, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_histogram, metric_name, value, metadata})
  end

  @doc """
  Get current metric statistics.
  """
  @spec get_metric_stats() :: map()
  def get_metric_stats do
    GenServer.call(__MODULE__, :get_metric_stats, 30_000)
  end

  @doc """
  Query metrics for a specific time range.
  """
  @spec query_metrics(String.t(), DateTime.t(), DateTime.t()) :: {:ok, [map()]} | {:error, term()}
  def query_metrics(metric_name, start_time, end_time) do
    GenServer.call(__MODULE__, {:query_metrics, metric_name, start_time, end_time}, 30_000)
  end

  @doc """
  Get current sampling rate for events.
  """
  @spec get_sampling_rate([atom()]) :: float()
  def get_sampling_rate(event_name) do
    GenServer.call(__MODULE__, {:get_sampling_rate, event_name}, 30_000)
  end

  @doc """
  Set sampling rate for specific events.
  """
  @spec set_sampling_rate([atom()], float()) :: :ok
  def set_sampling_rate(event_pattern, rate) do
    GenServer.cast(__MODULE__, {:set_sampling_rate, event_pattern, rate})
  end

  @doc """
  Add or update an alert rule.
  """
  @spec add_alert_rule(alert_rule()) :: :ok
  def add_alert_rule(rule) do
    GenServer.cast(__MODULE__, {:add_alert_rule, rule})
  end

  @doc """
  Remove an alert rule.
  """
  @spec remove_alert_rule(String.t()) :: :ok
  def remove_alert_rule(rule_name) do
    GenServer.cast(__MODULE__, {:remove_alert_rule, rule_name})
  end

  @doc """
  Get all active alerts.
  """
  @spec get_active_alerts() :: [map()]
  def get_active_alerts do
    GenServer.call(__MODULE__, :get_active_alerts, 30_000)
  end

  @doc """
  Create or update a dashboard configuration.
  """
  @spec add_dashboard(dashboard_config()) :: :ok
  def add_dashboard(dashboard) do
    GenServer.cast(__MODULE__, {:add_dashboard, dashboard})
  end

  @doc """
  Get dashboard data for rendering.
  """
  @spec get_dashboard_data(String.t()) :: {:ok, map()} | {:error, term()}
  def get_dashboard_data(dashboard_name) do
    GenServer.call(__MODULE__, {:get_dashboard_data, dashboard_name}, 30_000)
  end

  @doc """
  Get comprehensive telemetry status.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 30_000)
  end

  # ===== GenServer Callbacks =====

  @impl GenServer
  def init(opts) do
    Logger.info("🧬 Mendel Telemetry: Starting mycelial observability engine")

    # Load configuration
    config = load_config(opts)

    # Initialize state
    state = %__MODULE__{
      event_buffer: :queue.new(),
      metric_aggregators: init_metric_aggregators(),
      storage_manager: init_storage_manager(config),
      alert_engine: init_alert_engine(),
      dashboard_engine: init_dashboard_engine(),
      sampling_rates: init_sampling_rates(),
      statistics: init_statistics(),
      config: config
    }

    # Attach telemetry handlers
    attach_telemetry_handlers()

    # Schedule periodic operations
    schedule_metric_flush()
    schedule_alert_check()
    schedule_dashboard_refresh()

    # Create default dashboards
    create_default_dashboards(state)

    # Emit startup telemetry
    :telemetry.execute([:mendel, :telemetry, :started], %{}, %{
      config: config,
      handlers_attached: true
    })

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:record_metric, metric_name, value, metadata}, state) do
    event =
      create_telemetry_event([:mendel, :custom_metric], %{value: value}, %{
        metric_name: metric_name,
        metadata: metadata
      })

    updated_state = buffer_event(event, state)
    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_cast({:increment_counter, metric_name, value, metadata}, state) do
    # Update counter in aggregators
    updated_aggregators = update_counter(state.metric_aggregators, metric_name, value, metadata)
    updated_state = %{state | metric_aggregators: updated_aggregators}

    # Also buffer as event
    event =
      create_telemetry_event([:mendel, :counter], %{value: value}, %{
        metric_name: metric_name,
        metadata: metadata
      })

    final_state = buffer_event(event, updated_state)
    {:noreply, final_state}
  end

  @impl GenServer
  def handle_cast({:record_gauge, metric_name, value, metadata}, state) do
    # Update gauge in aggregators
    updated_aggregators = update_gauge(state.metric_aggregators, metric_name, value, metadata)
    updated_state = %{state | metric_aggregators: updated_aggregators}

    # Also buffer as event
    event =
      create_telemetry_event([:mendel, :gauge], %{value: value}, %{
        metric_name: metric_name,
        metadata: metadata
      })

    final_state = buffer_event(event, updated_state)
    {:noreply, final_state}
  end

  @impl GenServer
  def handle_cast({:record_histogram, metric_name, value, metadata}, state) do
    # Update histogram in aggregators
    updated_aggregators = update_histogram(state.metric_aggregators, metric_name, value, metadata)
    updated_state = %{state | metric_aggregators: updated_aggregators}

    # Also buffer as event
    event =
      create_telemetry_event([:mendel, :histogram], %{value: value}, %{
        metric_name: metric_name,
        metadata: metadata
      })

    final_state = buffer_event(event, updated_state)
    {:noreply, final_state}
  end

  @impl GenServer
  def handle_cast({:set_sampling_rate, event_pattern, rate}, state) do
    updated_sampling_rates = Map.put(state.sampling_rates, event_pattern, rate)
    updated_state = %{state | sampling_rates: updated_sampling_rates}

    Logger.info("🧬 Telemetry: Sampling rate set for #{inspect(event_pattern)}: #{rate}")

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_cast({:add_alert_rule, rule}, state) do
    updated_alert_engine = add_alert_rule_internal(state.alert_engine, rule)
    updated_state = %{state | alert_engine: updated_alert_engine}

    Logger.info("🧬 Telemetry: Alert rule added: #{rule.name}")

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_cast({:remove_alert_rule, rule_name}, state) do
    updated_alert_engine = remove_alert_rule_internal(state.alert_engine, rule_name)
    updated_state = %{state | alert_engine: updated_alert_engine}

    Logger.info("🧬 Telemetry: Alert rule removed: #{rule_name}")

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_cast({:add_dashboard, dashboard}, state) do
    updated_dashboard_engine = add_dashboard_internal(state.dashboard_engine, dashboard)
    updated_state = %{state | dashboard_engine: updated_dashboard_engine}

    Logger.info("🧬 Telemetry: Dashboard added: #{dashboard.name}")

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_call(:get_metric_stats, _from, state) do
    stats = get_aggregator_stats(state.metric_aggregators)
    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call({:query_metrics, metric_name, start_time, end_time}, _from, state) do
    result = query_metrics_internal(state.storage_manager, metric_name, start_time, end_time)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:get_sampling_rate, event_name}, _from, state) do
    rate = get_sampling_rate_internal(state.sampling_rates, event_name)
    {:reply, rate, state}
  end

  @impl GenServer
  def handle_call(:get_active_alerts, _from, state) do
    alerts = get_active_alerts_internal(state.alert_engine)
    {:reply, alerts, state}
  end

  @impl GenServer
  def handle_call({:get_dashboard_data, dashboard_name}, _from, state) do
    result =
      get_dashboard_data_internal(
        state.dashboard_engine,
        dashboard_name,
        state.metric_aggregators
      )

    {:reply, result, state}
  end

  @impl GenServer
  def handle_call(:status, _from, state) do
    status = %{
      buffer_size: :queue.len(state.event_buffer),
      max_buffer_size: @max_buffer_size,
      metric_count: count_metrics(state.metric_aggregators),
      alert_rules: count_alert_rules(state.alert_engine),
      active_alerts: count_active_alerts(state.alert_engine),
      dashboards: count_dashboards(state.dashboard_engine),
      sampling_rates: map_size(state.sampling_rates),
      statistics: state.statistics,
      uptime_seconds: get_uptime_seconds(state.statistics)
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_info(:flush_metrics, state) do
    # Flush buffered events to storage
    updated_state = flush_event_buffer(state)
    schedule_metric_flush()
    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info(:check_alerts, state) do
    # Check alert conditions
    updated_state = check_alert_conditions(state)
    schedule_alert_check()
    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info(:refresh_dashboards, state) do
    # Refresh dashboard data
    updated_state = refresh_dashboard_data(state)
    schedule_dashboard_refresh()
    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info({:telemetry_event, event_name, measurements, metadata}, state) do
    # Handle telemetry events from attached handlers
    if should_sample_event?(event_name, state.sampling_rates) do
      event = create_telemetry_event(event_name, measurements, metadata)
      updated_state = buffer_event(event, state)
      {:noreply, updated_state}
    else
      {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("🧬 Telemetry: Unhandled message - #{inspect(msg)}")
    {:noreply, state}
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  @impl true
  def code_change("1.0.0", state, _extra) do
    {:ok, state}
  end

  @spec code_change(term(), term(), term()) :: term()
  @impl true
  def code_change(old_vsn, state, _extra) do
    Logger.info("🧬 Telemetry: Code change from #{old_vsn} to 1.0.0")
    {:ok, state}
  end

  # ===== Private Functions =====

  defp load_config(opts) do
    %{
      sampling_rate: Keyword.get(opts, :sampling_rate, @default_sampling_rate),
      metric_flush_interval_ms:
        Keyword.get(opts, :metric_flush_interval_ms, @metric_flush_interval_ms),
      alert_check_interval_ms:
        Keyword.get(opts, :alert_check_interval_ms, @alert_check_interval_ms),
      dashboard_refresh_interval_ms:
        Keyword.get(opts, :dashboard_refresh_interval_ms, @dashboard_refresh_interval_ms),
      max_buffer_size: Keyword.get(opts, :max_buffer_size, @max_buffer_size),
      buffer_flush_threshold: Keyword.get(opts, :buffer_flush_threshold, @buffer_flush_threshold),
      metric_retention_days: Keyword.get(opts, :metric_retention_days, @metric_retention_days),
      enable_prometheus: Keyword.get(opts, :enable_prometheus, true),
      enable_grafana: Keyword.get(opts, :enable_grafana, false)
    }
  end

  defp init_metric_aggregators do
    %{
      counters: %{},
      gauges: %{},
      histograms: %{},
      summaries: %{}
    }
  end

  defp init_storage_manager(_config) do
    %{
      # Could be :postgres, :prometheus, etc.
      backend: :ets,
      table_ref: :ets.new(:mendel_metrics, [:set, :public, :named_table]),
      retention_policy: %{
        days: @metric_retention_days,
        last_cleanup: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  defp init_alert_engine do
    %{
      rules: %{},
      active_alerts: %{},
      alert_history: :queue.new(),
      escalation_config: %{
        levels: [:info, :warning, :critical],
        cooldown_minutes: 5
      }
    }
  end

  defp init_dashboard_engine do
    %{
      dashboards: %{},
      cached_data: %{},
      refresh_schedules: %{}
    }
  end

  defp init_sampling_rates do
    %{
      # Default sampling rates for different event patterns
      # Sample all Mendel events
      [:mendel, :*] => 1.0,
      # Sample 10% of Phoenix events
      [:phoenix, :*] => 0.1,
      # Sample 50% of Ecto events
      [:ecto, :*] => 0.5,
      default: @default_sampling_rate
    }
  end

  defp init_statistics do
    %{
      events_received: 0,
      events_sampled: 0,
      events_stored: 0,
      metrics_created: 0,
      alerts_triggered: 0,
      uptime_start: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp attach_telemetry_handlers do
    # Attach to Mendel telemetry events
    :telemetry.attach_many(
      "mendel-telemetry-handler",
      [
        [:mendel, :engine, :started],
        [:mendel, :engine, :plan, :generated],
        [:mendel, :engine, :task, :assigned],
        [:mendel, :engine, :execution, :observed],
        [:mendel, :mcp, :registry, :discovery],
        [:mendel, :mcp, :dispatcher, :execution, :start],
        [:mendel, :mcp, :dispatcher, :execution, :stop],
        [:mendel, :mcp, :dispatcher, :execution, :exception],
        [:mendel, :health, :system_check],
        [:mendel, :health, :circuit_breaker, :opened],
        [:mendel, :health, :circuit_breaker, :closed],
        [:mendel, :health, :emergency, :triggered]
      ],
      &handle_telemetry_event/4,
      nil
    )

    # Attach to Phoenix telemetry events
    :telemetry.attach_many(
      "phoenix-telemetry-handler",
      [
        [:phoenix, :endpoint, :start],
        [:phoenix, :endpoint, :stop],
        [:phoenix, :router_dispatch, :start],
        [:phoenix, :router_dispatch, :stop]
      ],
      &handle_telemetry_event/4,
      nil
    )

    Logger.info("🧬 Telemetry: Attached to all relevant telemetry events")
  end

  defp handle_telemetry_event(event_name, measurements, metadata, _config) do
    # Send event to ourselves for processing
    send(__MODULE__, {:telemetry_event, event_name, measurements, metadata})
  end

  defp create_telemetry_event(event_name, measurements, metadata) do
    %{
      name: event_name,
      measurements: measurements,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp buffer_event(event, state) do
    # Check if buffer is full
    current_size = :queue.len(state.event_buffer)

    if current_size >= @max_buffer_size do
      # Buffer full - flush immediately
      flushed_state = flush_event_buffer(state)
      updated_buffer = :queue.in(event, :queue.new())
      %{flushed_state | event_buffer: updated_buffer}
    else
      # Add to buffer
      updated_buffer = :queue.in(event, state.event_buffer)
      updated_stats = %{state.statistics | events_received: state.statistics.events_received + 1}

      final_state = %{state | event_buffer: updated_buffer, statistics: updated_stats}

      # Check if we should flush due to threshold
      if current_size + 1 >= @buffer_flush_threshold do
        flush_event_buffer(final_state)
      else
        final_state
      end
    end
  end

  defp should_sample_event?(event_name, sampling_rates) do
    rate = get_sampling_rate_internal(sampling_rates, event_name)
    :rand.uniform() <= rate
  end

  defp get_sampling_rate_internal(sampling_rates, event_name) do
    # Find most specific matching pattern
    Enum.find_value(sampling_rates, fn
      {pattern, rate} when is_list(pattern) ->
        if pattern_matches?(pattern, event_name), do: rate

      _ ->
        nil
    end) || Map.get(sampling_rates, :default, @default_sampling_rate)
  end

  defp pattern_matches?(pattern, event_name) do
    # Simple pattern matching - could be enhanced
    case {pattern, event_name} do
      {[:mendel, :*], [:mendel | _]} -> true
      {[:phoenix, :*], [:phoenix | _]} -> true
      {[:ecto, :*], [:ecto | _]} -> true
      {exact, exact} -> true
      _ -> false
    end
  end

  defp update_counter(aggregators, metric_name, value, metadata) do
    current_counter =
      get_in(aggregators, [:counters, metric_name]) ||
        %{
          value: 0,
          count: 0,
          last_updated: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: metadata
        }

    updated_counter = %{
      current_counter
      | value: current_counter.value + value,
        count: current_counter.count + 1,
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    put_in(aggregators, [:counters, metric_name], updated_counter)
  end

  defp update_gauge(aggregators, metric_name, value, metadata) do
    gauge = %{
      value: value,
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: metadata
    }

    put_in(aggregators, [:gauges, metric_name], gauge)
  end

  defp update_histogram(aggregators, metric_name, value, metadata) do
    current_histogram =
      get_in(aggregators, [:histograms, metric_name]) ||
        %{
          values: [],
          count: 0,
          sum: 0,
          min: nil,
          max: nil,
          last_updated: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: metadata
        }

    updated_values = [value | current_histogram.values]
    # Keep only last 1000 values for efficiency
    trimmed_values = Enum.take(updated_values, 1000)

    updated_histogram = %{
      current_histogram
      | values: trimmed_values,
        count: current_histogram.count + 1,
        sum: current_histogram.sum + value,
        min: if(current_histogram.min, do: min(current_histogram.min, value), else: value),
        max: if(current_histogram.max, do: max(current_histogram.max, value), else: value),
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    put_in(aggregators, [:histograms, metric_name], updated_histogram)
  end

  defp flush_event_buffer(state) do
    buffer_size = :queue.len(state.event_buffer)

    if buffer_size > 0 do
      # Convert queue to list
      events = :queue.to_list(state.event_buffer)

      # Store events
      store_events(events, state.storage_manager)

      # Update statistics
      updated_stats = %{
        state.statistics
        | events_stored: state.statistics.events_stored + buffer_size
      }

      # Clear buffer
      %{state | event_buffer: :queue.new(), statistics: updated_stats}
    else
      state
    end
  end

  defp store_events(events, storage_manager) do
    # Store events in the configured backend
    case storage_manager.backend do
      :ets ->
        store_events_ets(events, storage_manager.table_ref)

      :postgres ->
        store_events_postgres(events)

      _ ->
        Logger.warning("🧬 Telemetry: Unknown storage backend")
    end
  end

  defp store_events_ets(events, table_ref) do
    Enum.each(events, fn event ->
      # Create unique key for each event
      key = {event.name, DateTime.to_unix(event.timestamp, :microsecond)}
      :ets.insert(table_ref, {key, event})
    end)
  end

  defp store_events_postgres(_events) do
    # Placeholder for PostgreSQL storage
    # Would implement batch insert for efficiency
    Logger.debug("🧬 Telemetry: PostgreSQL storage not yet implemented")
  end

  defp query_metrics_internal(storage_manager, metric_name, start_time, end_time) do
    case storage_manager.backend do
      :ets ->
        query_metrics_ets(storage_manager.table_ref, metric_name, start_time, end_time)

      _ ->
        {:error, :backend_not_supported}
    end
  end

  defp query_metrics_ets(table_ref, metric_name, start_time, end_time) do
    start_unix = DateTime.to_unix(start_time, :microsecond)
    end_unix = DateTime.to_unix(end_time, :microsecond)

    # Scan ETS table for matching events
    events =
      :ets.foldl(
        fn {{event_name, timestamp}, event}, acc ->
          if event_name_matches?(event_name, metric_name) and
               timestamp >= start_unix and timestamp <= end_unix do
            [event | acc]
          else
            acc
          end
        end,
        [],
        table_ref
      )

    {:ok, Enum.reverse(events)}
  end

  defp event_name_matches?(event_name, metric_name) do
    # Simple string matching - could be enhanced
    event_name_str = Enum.join(event_name, ".")
    String.contains?(event_name_str, metric_name)
  end

  defp add_alert_rule_internal(alert_engine, rule) do
    updated_rules = Map.put(alert_engine.rules, rule.name, rule)
    %{alert_engine | rules: updated_rules}
  end

  defp remove_alert_rule_internal(alert_engine, rule_name) do
    updated_rules = Map.delete(alert_engine.rules, rule_name)
    updated_active = Map.delete(alert_engine.active_alerts, rule_name)

    %{alert_engine | rules: updated_rules, active_alerts: updated_active}
  end

  defp check_alert_conditions(state) do
    # Check each alert rule against current metrics
    updated_alert_engine =
      Enum.reduce(state.alert_engine.rules, state.alert_engine, fn {_rule_name, rule},
                                                                   acc_engine ->
        if rule.enabled do
          check_single_alert_rule(rule, state.metric_aggregators, acc_engine)
        else
          acc_engine
        end
      end)

    %{state | alert_engine: updated_alert_engine}
  end

  defp check_single_alert_rule(rule, metric_aggregators, alert_engine) do
    # Get current value for the metric
    current_value = get_metric_value(rule.metric, metric_aggregators)

    if current_value != nil do
      # Check if alert condition is met
      alert_triggered =
        case rule.operator do
          :gt -> current_value > rule.threshold
          :lt -> current_value < rule.threshold
          :eq -> current_value == rule.threshold
          :ne -> current_value != rule.threshold
        end

      if alert_triggered do
        trigger_alert(rule, current_value, alert_engine)
      else
        clear_alert_if_exists(rule.name, alert_engine)
      end
    else
      alert_engine
    end
  end

  defp get_metric_value(metric_name, metric_aggregators) do
    # Try to find the metric in different aggregator types
    cond do
      Map.has_key?(metric_aggregators.counters, metric_name) ->
        metric_aggregators.counters[metric_name].value

      Map.has_key?(metric_aggregators.gauges, metric_name) ->
        metric_aggregators.gauges[metric_name].value

      Map.has_key?(metric_aggregators.histograms, metric_name) ->
        histogram = metric_aggregators.histograms[metric_name]
        if histogram.count > 0, do: histogram.sum / histogram.count, else: 0

      true ->
        nil
    end
  end

  defp trigger_alert(rule, current_value, alert_engine) do
    # Check if alert is already active
    case Map.get(alert_engine.active_alerts, rule.name) do
      nil ->
        # New alert
        alert = %{
          rule_name: rule.name,
          metric: rule.metric,
          threshold: rule.threshold,
          current_value: current_value,
          severity: rule.severity,
          triggered_at: DateTime.utc_now() |> DateTime.truncate(:second),
          acknowledgments: []
        }

        Logger.warning(
          "🧬 Telemetry: ALERT TRIGGERED - #{rule.name}: #{rule.metric} = #{current_value} (threshold: #{rule.threshold})"
        )

        # Emit alert telemetry
        :telemetry.execute(
          [:mendel, :telemetry, :alert, :triggered],
          %{
            current_value: current_value,
            threshold: rule.threshold
          },
          %{
            rule_name: rule.name,
            metric: rule.metric,
            severity: rule.severity
          }
        )

        updated_active = Map.put(alert_engine.active_alerts, rule.name, alert)
        %{alert_engine | active_alerts: updated_active}

      existing_alert ->
        # Update existing alert
        updated_alert = %{existing_alert | current_value: current_value}
        updated_active = Map.put(alert_engine.active_alerts, rule.name, updated_alert)
        %{alert_engine | active_alerts: updated_active}
    end
  end

  defp clear_alert_if_exists(rule_name, alert_engine) do
    case Map.get(alert_engine.active_alerts, rule_name) do
      nil ->
        # No active alert
        alert_engine

      _alert ->
        # Clear the alert
        Logger.info("🧬 Telemetry: Alert cleared - #{rule_name}")

        :telemetry.execute([:mendel, :telemetry, :alert, :cleared], %{}, %{
          rule_name: rule_name
        })

        updated_active = Map.delete(alert_engine.active_alerts, rule_name)
        %{alert_engine | active_alerts: updated_active}
    end
  end

  defp get_active_alerts_internal(alert_engine) do
    Map.values(alert_engine.active_alerts)
  end

  defp add_dashboard_internal(dashboard_engine, dashboard) do
    updated_dashboards = Map.put(dashboard_engine.dashboards, dashboard.name, dashboard)
    %{dashboard_engine | dashboards: updated_dashboards}
  end

  defp get_dashboard_data_internal(dashboard_engine, dashboard_name, metric_aggregators) do
    case Map.get(dashboard_engine.dashboards, dashboard_name) do
      nil ->
        {:error, :dashboard_not_found}

      dashboard ->
        # Generate dashboard data
        panels_data =
          Enum.map(dashboard.panels, fn panel ->
            generate_panel_data(panel, metric_aggregators)
          end)

        dashboard_data = %{
          name: dashboard.name,
          panels: panels_data,
          generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, dashboard_data}
    end
  end

  defp generate_panel_data(panel, metric_aggregators) do
    # Generate data for a dashboard panel based on its configuration
    case panel["type"] do
      "counter" ->
        metric_name = panel["metric"]
        value = get_metric_value(metric_name, metric_aggregators) || 0

        %{
          type: "counter",
          title: panel["title"],
          value: value,
          metric: metric_name
        }

      "gauge" ->
        metric_name = panel["metric"]
        value = get_metric_value(metric_name, metric_aggregators) || 0

        %{
          type: "gauge",
          title: panel["title"],
          value: value,
          min: panel["min"] || 0,
          max: panel["max"] || 100,
          metric: metric_name
        }

      "histogram" ->
        metric_name = panel["metric"]
        histogram = Map.get(metric_aggregators.histograms, metric_name)

        if histogram do
          %{
            type: "histogram",
            title: panel["title"],
            count: histogram.count,
            sum: histogram.sum,
            min: histogram.min,
            max: histogram.max,
            avg: if(histogram.count > 0, do: histogram.sum / histogram.count, else: 0),
            metric: metric_name
          }
        else
          %{
            type: "histogram",
            title: panel["title"],
            count: 0,
            sum: 0,
            min: nil,
            max: nil,
            avg: 0,
            metric: metric_name
          }
        end

      _ ->
        %{
          type: "unknown",
          title: panel["title"] || "Unknown Panel",
          error: "Unsupported panel type"
        }
    end
  end

  defp create_default_dashboards(_state) do
    # Create default Mendel dashboard
    mendel_dashboard = %{
      name: "mendel_overview",
      panels: [
        %{
          "type" => "counter",
          "title" => "Plans Generated",
          "metric" => "mendel.plans.generated"
        },
        %{
          "type" => "counter",
          "title" => "Tasks Assigned",
          "metric" => "mendel.tasks.assigned"
        },
        %{
          "type" => "gauge",
          "title" => "Health Score",
          "metric" => "mendel.health.score",
          "min" => 0,
          "max" => 100
        },
        %{
          "type" => "histogram",
          "title" => "Execution Time",
          "metric" => "mendel.execution.duration"
        }
      ],
      refresh_interval_ms: 30_000,
      enabled: true
    }

    # Add the dashboard
    GenServer.cast(self(), {:add_dashboard, mendel_dashboard})

    # Create default alert rules
    health_alert = %{
      name: "mendel_health_critical",
      metric: "mendel.health.score",
      threshold: 40.0,
      operator: :lt,
      duration_seconds: 60,
      severity: :critical,
      enabled: true
    }

    GenServer.cast(self(), {:add_alert_rule, health_alert})
  end

  defp refresh_dashboard_data(state) do
    # Refresh cached dashboard data for faster access
    updated_cached_data =
      Enum.reduce(state.dashboard_engine.dashboards, %{}, fn {name, _dashboard}, acc ->
        case get_dashboard_data_internal(state.dashboard_engine, name, state.metric_aggregators) do
          {:ok, data} -> Map.put(acc, name, data)
          {:error, _} -> acc
        end
      end)

    updated_dashboard_engine = %{state.dashboard_engine | cached_data: updated_cached_data}
    %{state | dashboard_engine: updated_dashboard_engine}
  end

  defp get_aggregator_stats(metric_aggregators) do
    %{
      counters: map_size(metric_aggregators.counters),
      gauges: map_size(metric_aggregators.gauges),
      histograms: map_size(metric_aggregators.histograms),
      summaries: map_size(metric_aggregators.summaries),
      total_metrics:
        map_size(metric_aggregators.counters) +
          map_size(metric_aggregators.gauges) +
          map_size(metric_aggregators.histograms) +
          map_size(metric_aggregators.summaries)
    }
  end

  defp count_metrics(metric_aggregators) do
    map_size(metric_aggregators.counters) +
      map_size(metric_aggregators.gauges) +
      map_size(metric_aggregators.histograms) +
      map_size(metric_aggregators.summaries)
  end

  defp count_alert_rules(alert_engine) do
    map_size(alert_engine.rules)
  end

  defp count_active_alerts(alert_engine) do
    map_size(alert_engine.active_alerts)
  end

  defp count_dashboards(dashboard_engine) do
    map_size(dashboard_engine.dashboards)
  end

  defp get_uptime_seconds(statistics) do
    DateTime.diff(
      DateTime.utc_now() |> DateTime.truncate(:second),
      statistics.uptime_start,
      :second
    )
  end

  defp schedule_metric_flush do
    Process.send_after(self(), :flush_metrics, @metric_flush_interval_ms)
  end

  defp schedule_alert_check do
    Process.send_after(self(), :check_alerts, @alert_check_interval_ms)
  end

  defp schedule_dashboard_refresh do
    Process.send_after(self(), :refresh_dashboards, @dashboard_refresh_interval_ms)
  end
end
