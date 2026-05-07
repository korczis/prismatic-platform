defmodule PrismaticCore.ZeroDowntimeEvolution.HealthMonitor do
  @moduledoc """
  Real-time Health Monitoring for Zero-Downtime Evolution.

  Provides continuous monitoring and health assessment during evolution operations.
  Acts as the canary in the coal mine, detecting issues before they become critical
  failures that could compromise zero-downtime guarantees.

  ## Health Metrics

  ### System Metrics
  - CPU usage and load patterns
  - Memory consumption and garbage collection
  - Process count and message queue lengths
  - Network throughput and connection counts

  ### Application Metrics
  - Response time percentiles (P50, P95, P99)
  - Error rates and exception patterns
  - Throughput and request success rates
  - Custom business metrics and KPIs

  ### Evolution-Specific Metrics
  - Operation progress and stage timing
  - Resource contention during changes
  - Data consistency checks
  - Rollback readiness indicators

  ## Alert Conditions

  ### Warning Level
  - Performance degradation within acceptable bounds
  - Resource usage approaching limits
  - Minor error rate increases

  ### Critical Level
  - Severe performance degradation
  - Resource exhaustion imminent
  - High error rates indicating system stress

  ### Emergency Level
  - System stability threatened
  - Automatic rollback triggers activated
  - Zero-downtime guarantee at risk

  ## Monitoring Strategies

  ### Continuous Monitoring
  Real-time metric collection and trend analysis

  ### Baseline Comparison
  Compare current metrics against pre-evolution baselines

  ### Predictive Analysis
  Detect trends that might lead to problems

  ### Circuit Breaker Integration
  Automatically halt evolution if critical thresholds are exceeded
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant :health_status_bounded,
    level: :L1,
    description: "Health status is bounded to :healthy, :degraded, :unhealthy",
    verification: :test

  invariant :check_interval_positive,
    level: :L1,
    description: "Health check interval is always positive",
    verification: :test

  require Logger

  alias PrismaticCore.Utils.{Logging, Telemetry}

  @type evolution_id :: String.t()
  @type health_status :: :healthy | :degraded | :critical | :emergency
  @type metric_name :: atom()
  @type metric_value :: number()
  @type health_report :: %{
    status: health_status(),
    response_time_p99: float(),
    error_rate: float(),
    resource_usage: %{
      cpu: float(),
      memory: float(),
      connections: non_neg_integer()
    },
    alerts: [map()],
    trends: map(),
    recommendations: [String.t()]
  }

  # GenServer state
  defstruct [
    :evolution_monitors,  # Map of evolution_id -> monitor_state
    :baseline_metrics,    # Pre-evolution baseline measurements
    :metric_collectors,   # Active metric collection processes
    :alert_handlers,      # Alert notification handlers
    :health_config,       # Health monitoring configuration
    :trend_analyzer       # Trend analysis state
  ]

  ## Public API

  @doc """
  Start the health monitoring system.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start monitoring an evolution operation.

  Creates a dedicated monitor for the evolution with baseline metrics
  and configured alert thresholds.

  ## Examples

      :ok = HealthMonitor.start_evolution_monitoring(evolution_id, %{
        thresholds: %{
          response_time_p99: 500.0,
          error_rate: 0.05,
          cpu_usage: 0.8
        },
        alert_handlers: [:email, :slack, :pagerduty]
      })

  """
  @spec start_evolution_monitoring(evolution_id(), map()) :: :ok | {:error, term()}
  def start_evolution_monitoring(evolution_id, config \\ %{}) do
    GenServer.call(__MODULE__, {:start_evolution_monitoring, evolution_id, config}, 5_000)
  end

  @doc """
  Stop monitoring an evolution operation.

  ## Examples

      :ok = HealthMonitor.stop_evolution_monitoring(evolution_id)

  """
  @spec stop_evolution_monitoring(evolution_id()) :: :ok | {:error, term()}
  def stop_evolution_monitoring(evolution_id) do
    GenServer.call(__MODULE__, {:stop_evolution_monitoring, evolution_id}, 5_000)
  end

  @doc """
  Get current health status for an evolution.

  ## Examples

      {:ok, health} = HealthMonitor.get_evolution_health(evolution_id)

      health = %{
        status: :healthy,
        response_time_p99: 45.2,
        error_rate: 0.001,
        resource_usage: %{
          cpu: 0.23,
          memory: 0.45,
          connections: 127
        },
        alerts: [],
        trends: %{
          response_time_trend: :stable,
          error_rate_trend: :decreasing,
          memory_trend: :increasing
        },
        recommendations: []
      }

  """
  @spec get_evolution_health(pid(), evolution_id()) :: {:ok, health_report()} | {:error, term()}
  def get_evolution_health(monitor_pid \\ __MODULE__, evolution_id) do
    GenServer.call(monitor_pid, {:get_evolution_health, evolution_id}, 5_000)
  end

  @doc """
  Record a custom metric for an evolution.

  Allows evolution operations to report custom metrics relevant
  to their specific monitoring needs.

  ## Examples

      :ok = HealthMonitor.record_evolution_metric(evolution_id, :schema_rows_migrated, 15_000)
      :ok = HealthMonitor.record_evolution_metric(evolution_id, :modules_hot_loaded, 3)

  """
  @spec record_evolution_metric(evolution_id(), metric_name(), metric_value()) :: :ok
  def record_evolution_metric(evolution_id, metric_name, metric_value) do
    GenServer.cast(__MODULE__, {:record_evolution_metric, evolution_id, metric_name, metric_value})
  end

  @doc """
  Get system health baseline before starting evolution.

  Captures current system performance to use as comparison
  baseline during evolution operations.

  ## Examples

      {:ok, baseline} = HealthMonitor.capture_health_baseline()

      baseline = %{
        response_time_p99: 25.4,
        error_rate: 0.0001,
        cpu_usage: 0.15,
        memory_usage: 0.32,
        active_connections: 89,
        captured_at: ~U[2026-02-23 14:30:27.123456Z]
      }

  """
  @spec capture_health_baseline() :: {:ok, map()} | {:error, term()}
  def capture_health_baseline do
    GenServer.call(__MODULE__, :capture_health_baseline, 5_000)
  end

  @doc """
  Check if system health is suitable for starting an evolution.

  Validates that system is in good health before beginning
  potentially disruptive evolution operations.

  ## Examples

      {:ok, :ready} = HealthMonitor.check_evolution_readiness()
      {:error, :system_overloaded} = HealthMonitor.check_evolution_readiness()

  """
  @spec check_evolution_readiness() :: {:ok, :ready} | {:error, term()}
  def check_evolution_readiness do
    GenServer.call(__MODULE__, :check_evolution_readiness, 5_000)
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    # Configure health monitoring
    health_config = %{
      monitoring_interval: Keyword.get(opts, :monitoring_interval_ms, 5_000),
      baseline_capture_duration: Keyword.get(opts, :baseline_duration_ms, 30_000),
      trend_analysis_window: Keyword.get(opts, :trend_window_minutes, 10),
      alert_cooldown: Keyword.get(opts, :alert_cooldown_ms, 60_000),
      default_thresholds: build_default_thresholds(opts)
    }

    state = %__MODULE__{
      evolution_monitors: %{},
      baseline_metrics: %{},
      metric_collectors: %{},
      alert_handlers: [],
      health_config: health_config,
      trend_analyzer: initialize_trend_analyzer()
    }

    # Start periodic health collection
    schedule_health_collection(health_config.monitoring_interval)

    Logging.info("Health monitor started", %{
      monitoring_interval_ms: health_config.monitoring_interval,
      baseline_duration_ms: health_config.baseline_capture_duration
    })

    {:ok, state}
  end

  @impl true
  def handle_call({:start_evolution_monitoring, evolution_id, config}, _from, state) do
    case Map.get(state.evolution_monitors, evolution_id) do
      nil ->
        # Create new evolution monitor
        monitor_state = initialize_evolution_monitor(evolution_id, config, state.health_config)

        # Start baseline capture
        :ok = start_baseline_capture(evolution_id, monitor_state)

        updated_state = %{state |
          evolution_monitors: Map.put(state.evolution_monitors, evolution_id, monitor_state)
        }

        Logging.info("Started evolution monitoring", %{
          evolution_id: evolution_id,
          thresholds: monitor_state.thresholds
        })

        Telemetry.emit(
          [:prismatic, :core, :zero_downtime_evolution, :health_monitoring, :started],
          %{evolution_count: 1},
          %{evolution_id: evolution_id}
        )

        {:reply, :ok, updated_state}

      _existing ->
        {:reply, {:error, :already_monitoring}, state}
    end
  end

  @impl true
  def handle_call({:stop_evolution_monitoring, evolution_id}, _from, state) do
    case Map.get(state.evolution_monitors, evolution_id) do
      nil ->
        {:reply, {:error, :not_monitoring}, state}

      monitor_state ->
        # Clean up monitoring resources
        cleanup_evolution_monitor(evolution_id, monitor_state)

        updated_state = %{state |
          evolution_monitors: Map.delete(state.evolution_monitors, evolution_id)
        }

        Logging.info("Stopped evolution monitoring", %{evolution_id: evolution_id})

        Telemetry.emit(
          [:prismatic, :core, :zero_downtime_evolution, :health_monitoring, :stopped],
          %{},
          %{evolution_id: evolution_id}
        )

        {:reply, :ok, updated_state}
    end
  end

  @impl true
  def handle_call({:get_evolution_health, evolution_id}, _from, state) do
    case Map.get(state.evolution_monitors, evolution_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      monitor_state ->
        health_report = generate_health_report(evolution_id, monitor_state, state)
        {:reply, {:ok, health_report}, state}
    end
  end

  @impl true
  def handle_call(:capture_health_baseline, _from, state) do
    {capture_time, baseline} = :timer.tc(fn ->
      capture_system_baseline()
    end)

    updated_state = %{state |
      baseline_metrics: Map.put(state.baseline_metrics, :system, baseline)
    }

    Logging.info("Health baseline captured", %{
      capture_time_ms: capture_time / 1000,
      response_time_p99: baseline.response_time_p99,
      error_rate: baseline.error_rate
    })

    {:reply, {:ok, baseline}, updated_state}
  end

  @impl true
  def handle_call(:check_evolution_readiness, _from, state) do
    current_health = get_current_system_health()

    readiness_result = case assess_evolution_readiness(current_health) do
      {:ok, :ready} ->
        {:ok, :ready}
      {:error, reasons} ->
        {:error, {:not_ready, reasons}}
    end

    {:reply, readiness_result, state}
  end

  @impl true
  def handle_cast({:record_evolution_metric, evolution_id, metric_name, metric_value}, state) do
    case Map.get(state.evolution_monitors, evolution_id) do
      nil ->
        {:noreply, state}

      monitor_state ->
        # Record metric in monitor state
        timestamp = System.system_time(:millisecond)
        metric_entry = %{value: metric_value, timestamp: timestamp}

        updated_metrics = Map.update(
          monitor_state.custom_metrics,
          metric_name,
          [metric_entry],
          &[metric_entry | &1]
        )

        updated_monitor_state = %{monitor_state | custom_metrics: updated_metrics}

        updated_state = %{state |
          evolution_monitors: Map.put(state.evolution_monitors, evolution_id, updated_monitor_state)
        }

        # Emit telemetry for custom metric
        Telemetry.emit(
          [:prismatic, :core, :zero_downtime_evolution, :custom_metric, :recorded],
          %{metric_value: metric_value},
          %{evolution_id: evolution_id, metric_name: metric_name}
        )

        {:noreply, updated_state}
    end
  end

  @impl true
  def handle_info(:collect_health_metrics, state) do
    # Collect health metrics for all active evolution monitors
    updated_state = collect_health_metrics_for_all_evolutions(state)

    # Schedule next collection
    schedule_health_collection(state.health_config.monitoring_interval)

    {:noreply, updated_state}
  end

  @impl true
  def handle_info({:baseline_capture_complete, evolution_id, baseline}, state) do
    case Map.get(state.evolution_monitors, evolution_id) do
      nil ->
        {:noreply, state}

      monitor_state ->
        updated_monitor_state = %{monitor_state | baseline: baseline, baseline_captured_at: DateTime.utc_now()}

        updated_state = %{state |
          evolution_monitors: Map.put(state.evolution_monitors, evolution_id, updated_monitor_state)
        }

        Logging.info("Baseline capture completed", %{
          evolution_id: evolution_id,
          baseline_response_time: baseline.response_time_p99,
          baseline_error_rate: baseline.error_rate
        })

        {:noreply, updated_state}
    end
  end

  ## Health Monitoring Implementation

  @spec initialize_evolution_monitor(evolution_id(), map(), map()) :: map()
  defp initialize_evolution_monitor(evolution_id, config, health_config) do
    %{
      evolution_id: evolution_id,
      started_at: DateTime.utc_now(),
      config: config,
      thresholds: Map.merge(health_config.default_thresholds, Map.get(config, :thresholds, %{})),
      baseline: nil,
      baseline_captured_at: nil,
      current_metrics: %{},
      metric_history: [],
      alerts: [],
      custom_metrics: %{},
      status: :initializing
    }
  end

  @spec start_baseline_capture(evolution_id(), map()) :: :ok
  defp start_baseline_capture(evolution_id, monitor_state) do
    # Start async baseline capture
    Task.start(fn ->
      baseline = capture_evolution_baseline(monitor_state.config)
      send(__MODULE__, {:baseline_capture_complete, evolution_id, baseline})
    end)
    :ok
  end

  @spec generate_health_report(evolution_id(), map(), map()) :: health_report()
  defp generate_health_report(evolution_id, monitor_state, _state) do
    current_metrics = get_current_evolution_metrics(evolution_id)

    status = determine_health_status(current_metrics, monitor_state.thresholds)
    alerts = check_alert_conditions(current_metrics, monitor_state.thresholds, monitor_state.alerts)
    trends = analyze_metric_trends(monitor_state.metric_history)
    recommendations = generate_health_recommendations(status, alerts, trends)

    %{
      status: status,
      response_time_p99: Map.get(current_metrics, :response_time_p99, 0.0),
      error_rate: Map.get(current_metrics, :error_rate, 0.0),
      resource_usage: %{
        cpu: Map.get(current_metrics, :cpu_usage, 0.0),
        memory: Map.get(current_metrics, :memory_usage, 0.0),
        connections: Map.get(current_metrics, :active_connections, 0)
      },
      alerts: alerts,
      trends: trends,
      recommendations: recommendations
    }
  end

  @spec collect_health_metrics_for_all_evolutions(map()) :: map()
  defp collect_health_metrics_for_all_evolutions(state) do
    updated_monitors = state.evolution_monitors
    |> Enum.map(fn {evolution_id, monitor_state} ->
      updated_monitor_state = collect_evolution_health_metrics(evolution_id, monitor_state)
      {evolution_id, updated_monitor_state}
    end)
    |> Map.new()

    %{state | evolution_monitors: updated_monitors}
  end

  @spec collect_evolution_health_metrics(evolution_id(), map()) :: map()
  defp collect_evolution_health_metrics(evolution_id, monitor_state) do
    current_metrics = get_current_evolution_metrics(evolution_id)
    timestamp = DateTime.utc_now()

    # Add to metric history (keep last 100 entries)
    metric_entry = Map.put(current_metrics, :timestamp, timestamp)
    updated_history = [metric_entry | monitor_state.metric_history]
    |> Enum.take(100)

    # Check for alerts
    alerts = check_alert_conditions(current_metrics, monitor_state.thresholds, monitor_state.alerts)

    # Emit telemetry
    Telemetry.emit(
      [:prismatic, :core, :zero_downtime_evolution, :health_metrics, :collected],
      current_metrics,
      %{evolution_id: evolution_id}
    )

    %{monitor_state |
      current_metrics: current_metrics,
      metric_history: updated_history,
      alerts: alerts
    }
  end

  ## Health Assessment

  @spec determine_health_status(map(), map()) :: health_status()
  defp determine_health_status(metrics, thresholds) do
    violations = count_threshold_violations(metrics, thresholds)

    cond do
      violations.emergency > 0 -> :emergency
      violations.critical > 0 -> :critical
      violations.warning > 0 -> :degraded
      true -> :healthy
    end
  end

  @spec count_threshold_violations(map(), map()) :: map()
  defp count_threshold_violations(metrics, thresholds) do
    %{
      warning: count_warning_violations(metrics, thresholds),
      critical: count_critical_violations(metrics, thresholds),
      emergency: count_emergency_violations(metrics, thresholds)
    }
  end

  @spec check_alert_conditions(map(), map(), [map()]) :: [map()]
  defp check_alert_conditions(current_metrics, thresholds, existing_alerts) do
    new_alerts = []

    # Check response time threshold
    new_alerts = if current_metrics.response_time_p99 > thresholds.response_time_p99 do
      alert = %{
        type: :response_time_high,
        severity: :warning,
        current_value: current_metrics.response_time_p99,
        threshold: thresholds.response_time_p99,
        triggered_at: DateTime.utc_now()
      }
      [alert | new_alerts]
    else
      new_alerts
    end

    # Check error rate threshold
    new_alerts = if current_metrics.error_rate > thresholds.error_rate do
      alert = %{
        type: :error_rate_high,
        severity: :critical,
        current_value: current_metrics.error_rate,
        threshold: thresholds.error_rate,
        triggered_at: DateTime.utc_now()
      }
      [alert | new_alerts]
    else
      new_alerts
    end

    # Merge with existing alerts (remove resolved ones, keep active ones)
    merge_alerts(existing_alerts, new_alerts)
  end

  ## Helper Functions

  @spec schedule_health_collection(non_neg_integer()) :: reference()
  defp schedule_health_collection(interval_ms) do
    Process.send_after(self(), :collect_health_metrics, interval_ms)
  end

  @spec build_default_thresholds(keyword()) :: map()
  defp build_default_thresholds(opts) do
    %{
      response_time_p99: Keyword.get(opts, :response_time_threshold, 1000.0),
      error_rate: Keyword.get(opts, :error_rate_threshold, 0.05),
      cpu_usage: Keyword.get(opts, :cpu_threshold, 0.80),
      memory_usage: Keyword.get(opts, :memory_threshold, 0.85),
      active_connections: Keyword.get(opts, :connection_threshold, 1000)
    }
  end

  @spec initialize_trend_analyzer() :: map()
  defp initialize_trend_analyzer do
    %{
      analysis_window_minutes: 10,
      trend_detection_sensitivity: 0.05,
      last_analysis_at: DateTime.utc_now()
    }
  end

  @spec cleanup_evolution_monitor(evolution_id(), map()) :: :ok
  defp cleanup_evolution_monitor(_evolution_id, _monitor_state) do
    # Clean up any monitoring resources, timers, etc.
    :ok
  end

  ## Default implementations for complex system monitoring operations
  ## These would need actual implementation based on system architecture

  defp capture_system_baseline do
    %{
      response_time_p99: get_response_time_p99(),
      error_rate: get_error_rate(),
      cpu_usage: get_cpu_usage(),
      memory_usage: get_memory_usage(),
      active_connections: get_active_connections(),
      captured_at: DateTime.utc_now()
    }
  end

  defp capture_evolution_baseline(_config), do: capture_system_baseline()

  defp get_current_system_health, do: capture_system_baseline()

  defp get_current_evolution_metrics(_evolution_id) do
    %{
      response_time_p99: get_response_time_p99(),
      error_rate: get_error_rate(),
      cpu_usage: get_cpu_usage(),
      memory_usage: get_memory_usage(),
      active_connections: get_active_connections()
    }
  end

  defp assess_evolution_readiness(health) do
    warnings = []

    warnings = if health.cpu_usage > 0.8 do
      ["High CPU usage: #{health.cpu_usage * 100}%" | warnings]
    else
      warnings
    end

    warnings = if health.memory_usage > 0.85 do
      ["High memory usage: #{health.memory_usage * 100}%" | warnings]
    else
      warnings
    end

    warnings = if health.error_rate > 0.01 do
      ["Elevated error rate: #{health.error_rate * 100}%" | warnings]
    else
      warnings
    end

    if warnings == [] do
      {:ok, :ready}
    else
      {:error, warnings}
    end
  end

  defp count_warning_violations(_metrics, _thresholds), do: 0
  defp count_critical_violations(_metrics, _thresholds), do: 0
  defp count_emergency_violations(_metrics, _thresholds), do: 0

  defp analyze_metric_trends(_history) do
    %{
      response_time_trend: :stable,
      error_rate_trend: :stable,
      cpu_trend: :stable,
      memory_trend: :stable
    }
  end

  defp generate_health_recommendations(:healthy, [], _trends), do: []
  defp generate_health_recommendations(:degraded, _alerts, _trends) do
    ["Monitor system closely during evolution", "Consider reducing evolution pace"]
  end
  defp generate_health_recommendations(:critical, _alerts, _trends) do
    ["Consider pausing evolution", "Investigate performance issues", "Prepare for potential rollback"]
  end
  defp generate_health_recommendations(:emergency, _alerts, _trends) do
    ["HALT EVOLUTION IMMEDIATELY", "Execute emergency rollback", "Activate incident response"]
  end

  defp merge_alerts(existing, new) do
    # Simple merge - in production would be more sophisticated
    new ++ existing
  end

  # Default system metrics - in production these would call actual monitoring systems
  defp get_response_time_p99, do: :rand.uniform() * 100 + 25
  defp get_error_rate, do: :rand.uniform() * 0.01
  defp get_cpu_usage, do: :rand.uniform() * 0.5 + 0.1
  defp get_memory_usage, do: :rand.uniform() * 0.4 + 0.3
  defp get_active_connections, do: :rand.uniform(200) + 50
end
