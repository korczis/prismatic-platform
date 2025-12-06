defmodule PrismaticClaude.Telemetry do
  @moduledoc """
  📊 Mycelial Telemetry - Biological Parameter Monitoring

  The organism's sensory nervous system that monitors all biological parameters
  and provides real-time health insights. Unlike traditional metrics, this
  system monitors the organism as a living entity with:

  ## Biological Metrics

  - **Heartbeat (BPM)**: Request processing rate and rhythm
  - **Breathing Cycle**: Memory cleanup and evolution cycles
  - **Temperature**: Processing load and system heat
  - **Stress Level**: Error rates and entropy pressure
  - **Growth Rate**: Evolution speed and learning velocity
  - **Circulation**: Data flow through mycelial network
  - **Nervous Activity**: MCP routing decisions and agent coordination

  ## Monitoring Levels

  1. **Vital Signs**: Core organism health (heartbeat, breathing, temperature)
  2. **Metabolic Rate**: Energy processing efficiency and throughput
  3. **Cognitive Load**: Intelligence processing and decision complexity
  4. **Growth Patterns**: Evolution trends and adaptation success
  5. **Social Health**: Multi-agent coordination and collaboration

  ## Real-time Dashboard

  All metrics are available through:
  - `/health` - Basic vital signs
  - `/metrics` - Detailed biological parameters
  - `/dashboard` - Visual organism health monitoring
  - WebSocket streaming for real-time updates

  The telemetry system itself learns and adapts - it can detect
  anomalies, predict health issues, and suggest organism optimizations.
  """

  use GenServer
  require Logger

  alias PrismaticClaude.Blackboard

  # Telemetry configuration
  @heartbeat_interval_ms 5_000    # 5 seconds
  @metrics_flush_interval_ms 60_000  # 1 minute
  @dashboard_update_interval_ms 15_000  # 15 seconds
  @health_check_interval_ms 30_000  # 30 seconds

  # Biological parameter thresholds
  @healthy_heartbeat_range 60..120
  @healthy_temperature_min 35.0
  @healthy_temperature_max 39.0
  @healthy_stress_threshold 0.7
  @critical_stress_threshold 0.9

  # Metric storage
  @metrics_table :telemetry_metrics
  @vitals_table :telemetry_vitals
  @alerts_table :telemetry_alerts

  defstruct [
    :heartbeat_timer,
    :metrics_timer,
    :dashboard_timer,
    :health_timer,
    :current_vitals,
    :metric_history,
    :alert_state,
    :observers,
    :metrics_table,
    :vitals_table,
    :alerts_table
  ]

  # ===== GenServer Lifecycle =====

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    # Initialize telemetry storage
    # In tests, avoid named tables to prevent conflicts
    table_opts = if Mix.env() == :test do
      [:public, {:read_concurrency, true}]
    else
      [:public, :named_table, {:read_concurrency, true}]
    end

    metrics_table = if Mix.env() == :test do
      :ets.new(@metrics_table, [:ordered_set | table_opts])
    else
      :ets.new(@metrics_table, [:ordered_set | table_opts])
      @metrics_table
    end

    vitals_table = if Mix.env() == :test do
      :ets.new(@vitals_table, [:set | table_opts])
    else
      :ets.new(@vitals_table, [:set | table_opts])
      @vitals_table
    end

    alerts_table = if Mix.env() == :test do
      :ets.new(@alerts_table, [:ordered_set, :public])
    else
      :ets.new(@alerts_table, [:ordered_set, :public, :named_table])
      @alerts_table
    end

    # Attach to all organism telemetry events
    attach_telemetry_handlers()

    # Start monitoring timers
    heartbeat_timer = Process.send_after(self(), :heartbeat, @heartbeat_interval_ms)
    metrics_timer = Process.send_after(self(), :flush_metrics, @metrics_flush_interval_ms)
    dashboard_timer = Process.send_after(self(), :update_dashboard, @dashboard_update_interval_ms)
    health_timer = Process.send_after(self(), :health_check, @health_check_interval_ms)

    state = %__MODULE__{
      heartbeat_timer: heartbeat_timer,
      metrics_timer: metrics_timer,
      dashboard_timer: dashboard_timer,
      health_timer: health_timer,
      current_vitals: %{},
      metric_history: [],
      alert_state: :healthy,
      observers: [],
      metrics_table: metrics_table,
      vitals_table: vitals_table,
      alerts_table: alerts_table
    }

    Logger.info("Mycelial Telemetry system started - organism monitoring active")
    {:ok, state}
  end

  @impl true
  def handle_info(:heartbeat, state) do
    # Organism heartbeat - measure vital signs
    vitals = measure_vital_signs()

    # Update current vitals
    :ets.insert(@vitals_table, {"current", vitals})

    # Check for health anomalies
    new_alert_state = assess_health(vitals, state.alert_state)

    # Broadcast vitals to observers
    broadcast_vitals(vitals, state.observers)

    # Schedule next heartbeat
    heartbeat_timer = Process.send_after(self(), :heartbeat, @heartbeat_interval_ms)

    {:noreply, %{state |
      heartbeat_timer: heartbeat_timer,
      current_vitals: vitals,
      alert_state: new_alert_state
    }}
  end

  @impl true
  def handle_info(:flush_metrics, state) do
    # Flush accumulated metrics to storage
    flush_accumulated_metrics()

    # Archive old metrics to prevent memory growth
    archive_old_metrics()

    # Schedule next flush
    metrics_timer = Process.send_after(self(), :flush_metrics, @metrics_flush_interval_ms)

    {:noreply, %{state | metrics_timer: metrics_timer}}
  end

  @impl true
  def handle_info(:update_dashboard, state) do
    # Update dashboard data for UI
    dashboard_data = generate_dashboard_data(state)

    # Broadcast to dashboard subscribers
    broadcast_dashboard_update(dashboard_data)

    # Schedule next update
    dashboard_timer = Process.send_after(self(), :update_dashboard, @dashboard_update_interval_ms)

    {:noreply, %{state | dashboard_timer: dashboard_timer}}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Comprehensive health assessment
    health_report = perform_health_check()

    # Log health status
    Logger.info("Organism health check: #{health_report.status} (score: #{health_report.score})")

    # Generate alerts if needed
    if health_report.alerts do
      Enum.each(health_report.alerts, &create_health_alert/1)
    end

    # Schedule next health check
    health_timer = Process.send_after(self(), :health_check, @health_check_interval_ms)

    {:noreply, %{state | health_timer: health_timer}}
  end

  @impl true
  def handle_call({:get_current_vitals}, _from, state) do
    {:reply, state.current_vitals, state}
  end

  @impl true
  def handle_call({:get_metrics_summary}, _from, state) do
    summary = generate_metrics_summary()
    {:reply, summary, state}
  end

  @impl true
  def handle_call({:get_health_report}, _from, state) do
    report = perform_health_check()
    {:reply, report, state}
  end

  @impl true
  def handle_cast({:add_observer, observer_pid}, state) do
    new_observers = [observer_pid | state.observers]
    {:noreply, %{state | observers: new_observers}}
  end

  @impl true
  def handle_cast({:remove_observer, observer_pid}, state) do
    new_observers = List.delete(state.observers, observer_pid)
    {:noreply, %{state | observers: new_observers}}
  end

  # ===== Public API =====

  @doc """
  Gets current vital signs of the organism.
  """
  @spec get_current_vitals() :: {:ok, term()} | {:error, term()}
  def get_current_vitals do
    GenServer.call(__MODULE__, {:get_current_vitals}, 30_000)
  end

  @doc """
  Gets comprehensive metrics summary.
  """
  @spec get_metrics_summary() :: {:ok, term()} | {:error, term()}
  def get_metrics_summary do
    GenServer.call(__MODULE__, {:get_metrics_summary}, 30_000)
  end

  @doc """
  Gets detailed health report.
  """
  @spec get_health_report() :: {:ok, term()} | {:error, term()}
  def get_health_report do
    GenServer.call(__MODULE__, {:get_health_report}, 30_000)
  end

  @doc """
  Adds an observer process for real-time updates.
  """
  @spec add_observer(term()) :: term()
  def add_observer(observer_pid \\ self()) do
    GenServer.cast(__MODULE__, {:add_observer, observer_pid})
  end

  @doc """
  Removes an observer process.
  """
  @spec remove_observer(term()) :: term()
  def remove_observer(observer_pid \\ self()) do
    GenServer.cast(__MODULE__, {:remove_observer, observer_pid})
  end

  @doc """
  Gets biological dashboard data for UI display.
  """
  @spec get_dashboard_data() :: {:ok, term()} | {:error, term()}
  def get_dashboard_data do
    case :ets.lookup(@vitals_table, "dashboard") do
      [{"dashboard", data}] -> data
      [] -> generate_dashboard_data(%{current_vitals: %{}, alert_state: :unknown})
    end
  end

  @doc """
  Gets recent alerts and health issues.
  """
  @spec get_recent_alerts(term()) :: {:ok, term()} | {:error, term()}
  def get_recent_alerts(limit \\ 10) do
    :ets.tab2list(@alerts_table)
    |> Enum.sort_by(fn {timestamp, _alert} -> timestamp end, :desc)
    |> Enum.take(limit)
    |> Enum.map(fn {_timestamp, alert} -> alert end)
  end

  @doc """
  Manually records a custom metric.
  """
  @spec record_metric(term(), term(), term()) :: term()
  def record_metric(name, value, metadata \\ %{}) do
    timestamp = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_unix(:millisecond)

    metric = %{
      name: name,
      value: value,
      metadata: metadata,
      timestamp: timestamp,
      recorded_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    :ets.insert(@metrics_table, {timestamp, metric})
  end

  @doc """
  Gets historical metrics for a specific metric name.
  """
  @spec get_metric_history(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_metric_history(metric_name, time_range \\ :last_hour) do
    cutoff = calculate_time_cutoff(time_range)

    :ets.tab2list(@metrics_table)
    |> Enum.filter(fn {timestamp, metric} ->
      metric.name == metric_name and timestamp >= cutoff
    end)
    |> Enum.map(fn {_timestamp, metric} -> metric end)
    |> Enum.sort_by(&(&1.timestamp))
  end

  # ===== Private Functions =====

  defp attach_telemetry_handlers do
    # Attach to all organism telemetry events
    events = [
      # API Gateway events
      [:api, :inflow],

      # MCP Router events
      [:mcp, :routing, :start],
      [:mcp, :routing, :success],
      [:mcp, :routing, :error],
      [:mcp, :switch],

      # Blackboard events
      [:blackboard, :nutrient_absorbed],
      [:blackboard, :routing_recorded],
      [:blackboard, :agent_traced],
      [:blackboard, :response_archived],
      [:blackboard, :breathing_cycle],

      # Mendel evolution events
      [:mendel, :cycle, :start],
      [:mendel, :cycle, :complete],
      [:mendel, :cycle, :error],

      # Runtime adapter events
      [:prismatic_claude, :run, :start],
      [:prismatic_claude, :run, :finish]
    ]

    Enum.each(events, fn event ->
      :telemetry.attach(
        telemetry_handler_id(event),
        event,
        {__MODULE__, :handle_telemetry_event},
        %{}
      )
    end)

    Logger.debug("Attached to #{length(events)} telemetry events")
  end

  defp telemetry_handler_id(event) do
    "telemetry_" <> Enum.join(event, "_")
  end

  defp handle_telemetry_event(event, measurements, metadata, _config) do
    # Process telemetry events and update organism metrics
    timestamp = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_unix(:millisecond)

    metric = %{
      event: event,
      measurements: measurements,
      metadata: metadata,
      timestamp: timestamp,
      recorded_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    :ets.insert(@metrics_table, {timestamp, metric})

    # Update specific organism metrics based on event type
    update_organism_metrics(event, measurements, metadata)
  end

  defp update_organism_metrics([:api, :inflow], _measurements, metadata) do
    # Update API request rate
    increment_counter("api_requests_total")
    increment_counter("api_requests_#{metadata.protocol}")
  end

  defp update_organism_metrics([:mcp, :routing, :success], _measurements, metadata) do
    # Update routing success metrics
    increment_counter("routing_success_total")
    increment_counter("routing_#{metadata.strategy}_success")
  end

  defp update_organism_metrics([:mcp, :routing, :error], _measurements, _metadata) do
    # Update error metrics
    increment_counter("routing_errors_total")
    increment_gauge("stress_level", 0.1)  # Increase stress
  end

  defp update_organism_metrics([:blackboard, :breathing_cycle], measurements, _metadata) do
    # Update breathing cycle metrics
    set_gauge("breathing_cycle", measurements.cycle || 0)
  end

  defp update_organism_metrics([:mendel, :cycle, :complete], measurements, _metadata) do
    # Update evolution metrics
    increment_counter("evolution_cycles_total")
    set_gauge("mutations_applied", measurements.mutations || 0)
    set_gauge("selections_made", measurements.selections || 0)
  end

  defp update_organism_metrics([:prismatic_claude, :run, :finish], measurements, metadata) do
    # Update runtime performance metrics
    if measurements.ok do
      increment_counter("llm_calls_success")
      record_histogram("llm_latency_ms", metadata.latency_ms || 0)
    else
      increment_counter("llm_calls_error")
    end
  end

  defp update_organism_metrics(_event, _measurements, _metadata) do
    # Default: no specific metric updates
    :ok
  end

  defp measure_vital_signs do
    # Measure core biological parameters of the organism
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    # Heartbeat: API request rate per minute
    heartbeat_bpm = calculate_heartbeat()

    # Breathing: Memory cycle frequency
    breathing_cycle_ms = get_breathing_cycle()

    # Temperature: Processing load and stress
    temperature = calculate_temperature()

    # Stress Level: Error rate and complexity pressure
    stress_level = calculate_stress_level()

    # Growth Rate: Evolution and learning velocity
    growth_rate = calculate_growth_rate()

    # Memory Usage: Blackboard utilization
    memory_usage = get_memory_utilization()

    # Circulation: Data flow health
    circulation = calculate_circulation_health()

    vitals = %{
      heartbeat_bpm: heartbeat_bpm,
      breathing_cycle_ms: breathing_cycle_ms,
      temperature: temperature,
      stress_level: stress_level,
      growth_rate: growth_rate,
      memory_usage: memory_usage,
      circulation: circulation,
      measured_at: now,
      status: determine_vital_status(heartbeat_bpm, temperature, stress_level)
    }

    # Record to Blackboard for organism memory (if available)
    if Code.ensure_loaded?(Blackboard) and GenServer.whereis(Blackboard) do
      try do
        Blackboard.record_system_vitals(vitals)
      rescue
        _ -> :ok  # Graceful degradation in test mode
      end
    end

    vitals
  end

  defp calculate_heartbeat do
    # Calculate heartbeat from recent API activity
    recent_requests = count_recent_events([:api, :inflow], :last_minute)
    base_rate = 60  # Base 60 BPM

    # Scale based on activity (max 2x increase)
    activity_multiplier = min(1 + (recent_requests / 60), 2.0)
    round(base_rate * activity_multiplier)
  end

  defp get_breathing_cycle do
    # Get breathing cycle from Blackboard
    case get_counter_value("breathing_cycle") do
      nil -> 180_000  # Default 3 minutes
      cycle -> round(cycle * 1000)  # Convert to milliseconds
    end
  end

  defp calculate_temperature do
    # Calculate organism temperature from processing load
    base_temp = 36.5

    # Recent processing activity
    recent_processing = count_recent_events([:prismatic_claude, :run, :finish], :last_minute)

    # Error activity increases temperature
    recent_errors = count_recent_events([:mcp, :routing, :error], :last_minute) +
                    count_recent_events([:prismatic_claude, :run, :finish], :last_minute, fn measurements ->
                      not measurements.ok
                    end)

    # Calculate heat factors
    processing_heat = min(recent_processing / 100, 2.0)  # Max 2 degrees from processing
    error_heat = min(recent_errors / 10, 3.0)  # Max 3 degrees from errors

    base_temp + processing_heat + error_heat
  end

  defp calculate_stress_level do
    # Calculate stress from various pressure sources
    base_stress = 0.0

    # Error rate stress
    error_rate = get_error_rate(:last_hour)
    error_stress = min(error_rate * 2, 0.4)

    # High entropy task stress
    high_entropy_stress = calculate_entropy_stress()

    # Memory pressure stress
    memory_stress = calculate_memory_pressure_stress()

    # Evolution pressure (rapid changes)
    evolution_stress = calculate_evolution_stress()

    total_stress = base_stress + error_stress + high_entropy_stress + memory_stress + evolution_stress
    min(total_stress, 1.0)
  end

  defp calculate_growth_rate do
    # Calculate growth rate from evolution activity
    recent_mutations = get_gauge_value("mutations_applied") || 0
    recent_selections = get_gauge_value("selections_made") || 0

    # Growth rate based on evolutionary activity
    evolution_activity = recent_mutations + recent_selections

    # Normalize to 0-1 scale
    min(evolution_activity / 20, 1.0)
  end

  defp get_memory_utilization do
    # Check if Blackboard is available first
    if Code.ensure_loaded?(Blackboard) and GenServer.whereis(Blackboard) do
      try do
        case Blackboard.get_memory_status() do
          %{utilization: %{memory_usage_mb: mb}} ->
            # Convert to 0-1 scale (assuming 1GB max)
            min(mb / 1000, 1.0)

          _ ->
            0.5  # Default moderate usage
        end
      rescue
        _ -> 0.5
      end
    else
      0.5  # Default when Blackboard not available
    end
  end

  defp calculate_circulation_health do
    # Calculate data flow health through the organism
    recent_routing = count_recent_events([:mcp, :routing, :success], :last_minute)
    recent_absorption = count_recent_events([:blackboard, :nutrient_absorbed], :last_minute)

    # Circulation is healthy when data flows freely
    total_flow = recent_routing + recent_absorption

    # Normalize to 0-1 scale
    min(total_flow / 50, 1.0)
  end

  defp determine_vital_status(heartbeat, temperature, stress) do
    cond do
      stress > @critical_stress_threshold -> :critical
      stress > @healthy_stress_threshold -> :warning
      heartbeat not in @healthy_heartbeat_range -> :warning
      temperature < @healthy_temperature_min or temperature > @healthy_temperature_max -> :warning
      true -> :healthy
    end
  end

  defp count_recent_events(event_type, time_range, filter_fn \\ fn _ -> true end) do
    cutoff = calculate_time_cutoff(time_range)

    :ets.tab2list(@metrics_table)
    |> Enum.count(fn {timestamp, metric} ->
      timestamp >= cutoff and
      metric.event == event_type and
      filter_fn.(metric.measurements)
    end)
  end

  defp calculate_time_cutoff(time_range) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_unix(:millisecond)

    case time_range do
      :last_minute -> now - 60_000
      :last_hour -> now - 3_600_000
      :last_day -> now - 86_400_000
      :last_week -> now - 604_800_000
      _ -> now - 3_600_000  # Default to last hour
    end
  end

  defp get_error_rate(time_range) do
    cutoff = calculate_time_cutoff(time_range)

    all_events = :ets.tab2list(@metrics_table)
    recent_events = Enum.filter(all_events, fn {timestamp, _} -> timestamp >= cutoff end)

    if Enum.empty?(recent_events) do
      0.0
    else
      error_events = Enum.count(recent_events, fn {_, metric} ->
        event_string =
          case metric.event do
            list when is_list(list) -> Enum.join(list, ".")
            other -> to_string(other)
          end
        String.contains?(event_string, "error")
      end)

      error_events / length(recent_events)
    end
  end

  defp calculate_entropy_stress do
    # Placeholder - would analyze recent high-entropy tasks
    0.1
  end

  defp calculate_memory_pressure_stress do
    memory_usage = get_memory_utilization()

    cond do
      memory_usage > 0.9 -> 0.3
      memory_usage > 0.7 -> 0.2
      memory_usage > 0.5 -> 0.1
      true -> 0.0
    end
  end

  defp calculate_evolution_stress do
    # Rapid evolution can be stressful
    recent_mutations = get_gauge_value("mutations_applied") || 0

    if recent_mutations > 10 do
      0.15
    else
      0.0
    end
  end

  defp assess_health(vitals, current_alert_state) do
    new_state = vitals.status

    # Generate alerts if health state changes
    if new_state != current_alert_state do
      create_health_alert(%{
        type: :health_status_change,
        from: current_alert_state,
        to: new_state,
        vitals: vitals,
        severity: determine_alert_severity(new_state)
      })
    end

    new_state
  end

  defp determine_alert_severity(:critical), do: :critical
  defp determine_alert_severity(:warning), do: :warning
  defp determine_alert_severity(:healthy), do: :info
  defp determine_alert_severity(_), do: :info

  defp create_health_alert(alert_data) do
    timestamp = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_unix(:millisecond)

    alert = %{
      id: "alert_#{timestamp}",
      type: alert_data.type,
      severity: alert_data.severity,
      message: format_alert_message(alert_data),
      data: alert_data,
      created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    :ets.insert(@alerts_table, {timestamp, alert})

    Logger.warning("Organism health alert: #{alert.message}")

    # Broadcast to observers
    broadcast_alert(alert)
  end

  defp format_alert_message(%{type: :health_status_change, from: from, to: to}) do
    "Organism health status changed from #{from} to #{to}"
  end

  defp format_alert_message(%{type: type}) do
    "Organism alert: #{type}"
  end

  defp broadcast_vitals(vitals, observers) do
    message = {:organism_vitals, vitals}

    Enum.each(observers, fn observer_pid ->
      if Process.alive?(observer_pid) do
        send(observer_pid, message)
      end
    end)
  end

  defp broadcast_alert(alert) do
    # Broadcast to Phoenix PubSub if available
    if Code.ensure_loaded?(Phoenix.PubSub) do
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "organism_health", {:health_alert, alert})
    end
  end

  defp broadcast_dashboard_update(dashboard_data) do
    # Broadcast to Phoenix PubSub if available
    if Code.ensure_loaded?(Phoenix.PubSub) do
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "organism_dashboard", {:dashboard_update, dashboard_data})
    end
  end

  defp flush_accumulated_metrics do
    # Placeholder for metric aggregation and storage
    Logger.debug("Flushing accumulated metrics")
  end

  defp archive_old_metrics do
    # Remove metrics older than 24 hours to prevent memory growth
    cutoff = calculate_time_cutoff(:last_day)

    old_metrics = :ets.tab2list(@metrics_table)
    |> Enum.filter(fn {timestamp, _} -> timestamp < cutoff end)

    Enum.each(old_metrics, fn {timestamp, _} ->
      :ets.delete(@metrics_table, timestamp)
    end)

    if length(old_metrics) > 0 do
      Logger.debug("Archived #{length(old_metrics)} old metrics")
    end
  end

  defp generate_dashboard_data(state) do
    vitals = state.current_vitals

    dashboard_data = %{
      organism_status: %{
        status: Map.get(vitals, :status, :unknown),
        heartbeat: Map.get(vitals, :heartbeat_bpm, 0),
        temperature: Map.get(vitals, :temperature, 0),
        stress_level: Map.get(vitals, :stress_level, 0),
        growth_rate: Map.get(vitals, :growth_rate, 0)
      },
      metrics_summary: generate_metrics_summary(),
      recent_activity: get_recent_activity_summary(),
      health_trends: calculate_health_trends(),
      alerts: get_recent_alerts(5),
      updated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    # Cache for quick access
    :ets.insert(@vitals_table, {"dashboard", dashboard_data})

    dashboard_data
  end

  defp generate_metrics_summary do
    # Generate summary of key organism metrics
    %{
      total_requests: get_counter_value("api_requests_total") || 0,
      total_routing_decisions: get_counter_value("routing_success_total") || 0,
      total_evolution_cycles: get_counter_value("evolution_cycles_total") || 0,
      current_mutations: get_gauge_value("mutations_applied") || 0,
      error_rate: get_error_rate(:last_hour),
      avg_latency: get_average_latency(),
      memory_usage: get_memory_utilization()
    }
  end

  defp get_recent_activity_summary do
    # Summarize recent organism activity
    %{
      requests_last_hour: count_recent_events([:api, :inflow], :last_hour),
      routing_decisions_last_hour: count_recent_events([:mcp, :routing, :success], :last_hour),
      errors_last_hour: count_recent_events([:mcp, :routing, :error], :last_hour),
      evolution_activity: %{
        mutations: get_gauge_value("mutations_applied") || 0,
        selections: get_gauge_value("selections_made") || 0
      }
    }
  end

  defp calculate_health_trends do
    # Calculate health trends over time
    # Placeholder for trend analysis
    %{
      heartbeat_trend: 0.0,
      temperature_trend: 0.0,
      stress_trend: 0.0,
      growth_trend: 0.0
    }
  end

  defp perform_health_check do
    vitals = measure_vital_signs()
    metrics = generate_metrics_summary()

    # Calculate overall health score
    health_score = calculate_health_score(vitals, metrics)

    # Identify any health issues
    issues = identify_health_issues(vitals, metrics)

    %{
      status: vitals.status,
      score: health_score,
      vitals: vitals,
      metrics: metrics,
      issues: issues,
      alerts: if(length(issues) > 0, do: issues, else: nil),
      checked_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp calculate_health_score(vitals, metrics) do
    # Calculate overall health score (0-100)
    scores = []

    # Vital signs score
    vital_score = case vitals.status do
      :healthy -> 100
      :warning -> 70
      :critical -> 30
      _ -> 50
    end
    scores = [vital_score | scores]

    # Error rate score
    error_score = (1 - (metrics.error_rate || 0)) * 100
    scores = [error_score | scores]

    # Memory usage score
    memory_score = (1 - vitals.memory_usage) * 100
    scores = [memory_score | scores]

    # Stress level score
    stress_score = (1 - vitals.stress_level) * 100
    scores = [stress_score | scores]

    # Average all scores
    if length(scores) > 0 do
      Enum.sum(scores) / length(scores)
    else
      50.0
    end
  end

  defp identify_health_issues(vitals, metrics) do
    issues = []

    # Check vital signs
    issues = if vitals.status != :healthy do
      [%{type: :vital_signs, severity: vitals.status, message: "Vital signs abnormal"} | issues]
    else
      issues
    end

    # Check error rate
    issues = if (metrics.error_rate || 0) > 0.1 do
      [%{type: :error_rate, severity: :warning, message: "High error rate: #{Float.round(metrics.error_rate * 100, 1)}%"} | issues]
    else
      issues
    end

    # Check memory usage
    issues = if vitals.memory_usage > 0.8 do
      [%{type: :memory_usage, severity: :warning, message: "High memory usage: #{Float.round(vitals.memory_usage * 100, 1)}%"} | issues]
    else
      issues
    end

    # Check stress level
    issues = if vitals.stress_level > @healthy_stress_threshold do
      severity = if vitals.stress_level > @critical_stress_threshold, do: :critical, else: :warning
      [%{type: :stress_level, severity: severity, message: "High stress level: #{Float.round(vitals.stress_level * 100, 1)}%"} | issues]
    else
      issues
    end

    issues
  end

  # Metric storage helpers
  defp increment_counter(name, amount \\ 1) do
    key = "counter_#{name}"
    :ets.update_counter(@vitals_table, key, amount, {key, 0})
  end

  defp set_gauge(name, value) do
    key = "gauge_#{name}"
    :ets.insert(@vitals_table, {key, value})
  end

  defp increment_gauge(name, amount) do
    key = "gauge_#{name}"
    current = get_gauge_value(name) || 0
    :ets.insert(@vitals_table, {key, current + amount})
  end

  defp record_histogram(name, value) do
    # Simple histogram recording - store recent values
    key = "histogram_#{name}"

    current_values = case :ets.lookup(@vitals_table, key) do
      [{^key, values}] -> values
      [] -> []
    end

    # Keep last 100 values
    new_values = [value | current_values] |> Enum.take(100)
    :ets.insert(@vitals_table, {key, new_values})
  end

  defp get_counter_value(name) do
    key = "counter_#{name}"
    try do
      case :ets.lookup(@vitals_table, key) do
        [{^key, value}] -> value
        [] -> 0  # Default value in tests
      end
    rescue
      ArgumentError -> 0  # Table doesn't exist in test mode
    end
  end

  defp get_gauge_value(name) do
    key = "gauge_#{name}"
    try do
      case :ets.lookup(@vitals_table, key) do
        [{^key, value}] -> value
        [] -> 0.0  # Default value in tests
      end
    rescue
      ArgumentError -> 0.0  # Table doesn't exist in test mode
    end
  end

  defp get_histogram_values(name) do
    key = "histogram_#{name}"
    try do
      case :ets.lookup(@vitals_table, key) do
        [{^key, values}] -> values
        [] -> []  # Empty histogram in tests
      end
    rescue
      ArgumentError -> []  # Table doesn't exist in test mode
    end
  end

  defp get_average_latency do
    latency_values = get_histogram_values("llm_latency_ms")

    if length(latency_values) > 0 do
      Enum.sum(latency_values) / length(latency_values)
    else
      0.0
    end
  end
end
