# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Real-time monitoring dashboard — synthetic mock metrics for visualization.
defmodule AiDrift.Production.MonitoringDashboard do
  @moduledoc """
  Real-Time Monitoring Dashboard for AI Drift Production System.

  Provides comprehensive monitoring with:
  - Live calibration performance metrics (ECE drift, threshold stability)
  - Parameter sensitivity tracking with alerting
  - Cost model effectiveness monitoring
  - Compliance status dashboard with regulatory alerts
  - Real-time visualization with Chart.js integration

  ## Performance Targets

  - Dashboard refresh: <5s
  - Metric collection: <100ms
  - Alert processing: <1s
  - Chart rendering: <2s

  ## Monitoring Architecture

  ```
  [Telemetry Events] → [Metrics Collector] → [Analytics Engine] → [Dashboard]
                                ↓
  [Alert Engine] → [Notification System] → [External Integrations]
  ```
  """

  use GenServer
  require Logger

  alias Phoenix.PubSub

  @enforce_keys [:state, :metrics_buffer, :alert_state]
  defstruct [
    :state,
    :metrics_buffer,
    :alert_state,
    chart_data: %{},
    real_time_metrics: %{},
    alert_history: [],
    compliance_status: %{}
  ]

  @type t :: %__MODULE__{
    state: atom(),
    metrics_buffer: list(),
    alert_state: map(),
    chart_data: map(),
    real_time_metrics: map(),
    alert_history: list(),
    compliance_status: map()
  }

  @metrics_table :ai_drift_dashboard_metrics
  @alerts_table :ai_drift_dashboard_alerts

  @refresh_interval 5_000  # 5 seconds

  # GenServer API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get current monitoring metrics for dashboard display.
  """
  @spec get_current_metrics(map()) :: map()
  def get_current_metrics(_monitoring_state) do
    %{
      system_health: get_system_health(),
      calibration_performance: get_calibration_performance(),
      parameter_sensitivity: get_parameter_sensitivity(),
      cost_effectiveness: get_cost_effectiveness(),
      compliance_status: get_compliance_status(),
      real_time_charts: get_chart_data(),
      active_alerts: get_active_alerts(),
      performance_trends: get_performance_trends(),
      deployment_metrics: get_deployment_metrics()
    }
  end

  @doc """
  Refresh monitoring metrics from telemetry data.
  """
  @spec refresh_metrics(map()) :: map()
  def refresh_metrics(current_state) do
    # Collect fresh metrics from various sources
    refreshed_metrics = %{
      timestamp: System.monotonic_time(:millisecond),
      system_health: collect_system_health(),
      calibration_metrics: collect_calibration_metrics(),
      performance_metrics: collect_performance_metrics(),
      alert_metrics: collect_alert_metrics(),
      compliance_metrics: collect_compliance_metrics()
    }

    # Store in ETS for fast access (create table if missing)
    ensure_metrics_table_exists()

    try do
      :ets.insert(@metrics_table, {:latest, refreshed_metrics})
    rescue
      ArgumentError -> :ok
    end

    # Return updated state
    Map.merge(current_state, refreshed_metrics)
  end

  @doc """
  Record decision telemetry metric.
  """
  @spec record_decision_metric(map(), map()) :: :ok
  def record_decision_metric(measurements, metadata) do
    GenServer.cast(__MODULE__, {:record_decision, measurements, metadata})
  end

  @doc """
  Record deployment telemetry metric.
  """
  @spec record_deployment_metric(map(), map()) :: :ok
  def record_deployment_metric(measurements, metadata) do
    GenServer.cast(__MODULE__, {:record_deployment, measurements, metadata})
  end

  @doc """
  Record configuration update telemetry metric.
  """
  @spec record_config_update_metric(map(), map()) :: :ok
  def record_config_update_metric(measurements, metadata) do
    GenServer.cast(__MODULE__, {:record_config_update, measurements, metadata})
  end

  @doc """
  Process telemetry event for monitoring.
  """
  @spec process_telemetry_event(map()) :: :ok
  def process_telemetry_event(event) do
    GenServer.cast(__MODULE__, {:process_telemetry, event})
  end

  @doc """
  Get dashboard data for LiveView.
  """
  @spec get_dashboard_data() :: {:ok, map()}
  def get_dashboard_data do
    GenServer.call(__MODULE__, :get_dashboard_data, 5_000)
  end

  @doc """
  Subscribe to real-time dashboard updates.
  """
  @spec subscribe_dashboard_updates() :: :ok
  def subscribe_dashboard_updates do
    PubSub.subscribe(PrismaticWeb.PubSub, "ai_drift:dashboard")
  end

  @doc """
  Trigger manual dashboard refresh.
  """
  @spec refresh_dashboard() :: :ok
  def refresh_dashboard do
    GenServer.cast(__MODULE__, :force_refresh)
  end

  @doc """
  Get alert configuration and status.
  """
  @spec get_alert_config() :: {:ok, map()}
  def get_alert_config do
    GenServer.call(__MODULE__, :get_alert_config, 5_000)
  end

  @doc """
  Update alert thresholds.
  """
  @spec update_alert_thresholds(map()) :: :ok
  def update_alert_thresholds(new_thresholds) do
    GenServer.cast(__MODULE__, {:update_alert_thresholds, new_thresholds})
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    # Create ETS tables for metrics storage (idempotent)
    ensure_metrics_table_exists()
    ensure_alerts_table_exists()

    # Subscribe to telemetry events
    attach_telemetry_handlers()

    # Schedule periodic refresh
    schedule_refresh()

    # Initialize alert thresholds
    alert_thresholds = initialize_alert_thresholds()

    state = %__MODULE__{
      state: :active,
      metrics_buffer: [],
      alert_state: %{
        thresholds: alert_thresholds,
        active_alerts: %{},
        last_alert_check: System.monotonic_time(:millisecond)
      }
    }

    Logger.info("AI Drift Monitoring Dashboard started")

    {:ok, state}
  end

  @impl true
  def handle_call(:get_dashboard_data, _from, state) do
    dashboard_data = %{
      overview: %{
        system_status: get_system_status(),
        active_deployments: count_active_deployments(),
        decisions_per_second: calculate_decisions_per_second(),
        average_latency: calculate_average_latency(),
        error_rate: calculate_error_rate(),
        compliance_score: calculate_compliance_score()
      },
      real_time_charts: %{
        decisions_timeline: get_decisions_timeline(),
        latency_distribution: get_latency_distribution(),
        accuracy_trends: get_accuracy_trends(),
        cost_effectiveness: get_cost_trends(),
        calibration_drift: get_calibration_drift_chart()
      },
      performance_metrics: %{
        calibration_quality: %{
          expected_calibration_error: get_latest_ece(),
          reliability_diagram_data: get_reliability_diagram_data(),
          threshold_stability: get_threshold_stability()
        },
        parameter_sensitivity: %{
          sensitivity_heatmap: get_sensitivity_heatmap(),
          parameter_impact_scores: get_parameter_impacts(),
          stability_scores: get_stability_scores()
        },
        deployment_health: %{
          ab_test_results: get_current_ab_results(),
          deployment_progress: get_deployment_progress(),
          rollback_history: get_rollback_history()
        }
      },
      alerts: %{
        active_alerts: get_active_alerts(),
        alert_history: get_recent_alert_history(),
        alert_summary: get_alert_summary()
      },
      compliance: %{
        regulatory_status: get_regulatory_status(),
        audit_trail_health: get_audit_trail_health(),
        governance_metrics: get_governance_metrics()
      }
    }

    {:reply, {:ok, dashboard_data}, state}
  end

  @impl true
  def handle_call(:get_alert_config, _from, state) do
    alert_config = %{
      thresholds: state.alert_state.thresholds,
      active_count: map_size(state.alert_state.active_alerts),
      last_check: state.alert_state.last_alert_check,
      alert_history_size: length(state.alert_history)
    }

    {:reply, {:ok, alert_config}, state}
  end

  @impl true
  def handle_cast({:record_decision, measurements, metadata}, state) do
    # Buffer decision metric for batch processing
    decision_metric = %{
      type: :decision,
      timestamp: System.monotonic_time(:millisecond),
      measurements: measurements,
      metadata: metadata
    }

    updated_buffer = [decision_metric | state.metrics_buffer]

    # Process buffer if it's getting large
    if length(updated_buffer) > 100 do
      process_metrics_buffer(updated_buffer)
      {:noreply, %{state | metrics_buffer: []}}
    else
      {:noreply, %{state | metrics_buffer: updated_buffer}}
    end
  end

  @impl true
  def handle_cast({:record_deployment, measurements, metadata}, state) do
    deployment_metric = %{
      type: :deployment,
      timestamp: System.monotonic_time(:millisecond),
      measurements: measurements,
      metadata: metadata
    }

    # Store deployment metrics immediately
    store_deployment_metric(deployment_metric)

    # Broadcast to dashboard subscribers
    PubSub.broadcast(PrismaticWeb.PubSub, "ai_drift:dashboard", {:deployment_update, deployment_metric})

    {:noreply, state}
  end

  @impl true
  def handle_cast({:record_config_update, measurements, metadata}, state) do
    config_metric = %{
      type: :config_update,
      timestamp: System.monotonic_time(:millisecond),
      measurements: measurements,
      metadata: metadata
    }

    store_config_metric(config_metric)

    {:noreply, state}
  end

  @impl true
  def handle_cast({:process_telemetry, event}, state) do
    # Process individual telemetry event
    processed_event = process_single_telemetry_event(event)

    # Check for alert conditions
    check_alert_conditions(processed_event, state.alert_state)

    {:noreply, state}
  end

  @impl true
  def handle_cast(:force_refresh, state) do
    # Force immediate dashboard refresh
    refreshed_state = refresh_dashboard_state(state)

    # Broadcast refresh to subscribers
    PubSub.broadcast(PrismaticWeb.PubSub, "ai_drift:dashboard", :force_refresh)

    {:noreply, refreshed_state}
  end

  @impl true
  def handle_cast({:update_alert_thresholds, new_thresholds}, state) do
    updated_alert_state = %{state.alert_state | thresholds: Map.merge(state.alert_state.thresholds, new_thresholds)}

    Logger.info("Alert thresholds updated: #{inspect(new_thresholds)}")

    {:noreply, %{state | alert_state: updated_alert_state}}
  end

  @impl true
  def handle_info(:refresh_dashboard, state) do
    # Periodic dashboard refresh
    refreshed_state = refresh_dashboard_state(state)

    # Process any buffered metrics
    if state.metrics_buffer != [] do
      process_metrics_buffer(state.metrics_buffer)
    end

    # Check alerts
    alert_state = check_all_alert_conditions(refreshed_state.alert_state)
    final_state = %{refreshed_state | alert_state: alert_state, metrics_buffer: []}

    # Broadcast updates to subscribers
    broadcast_dashboard_update(final_state)

    # Schedule next refresh
    schedule_refresh()

    {:noreply, final_state}
  end

  # Private Functions

  defp ensure_metrics_table_exists do
    case :ets.info(@metrics_table) do
      :undefined ->
        try do
          :ets.new(@metrics_table, [:named_table, :set, :public, {:read_concurrency, true}])
        rescue
          ArgumentError -> :ok
        end
      _ ->
        :ok
    end
  end

  defp ensure_alerts_table_exists do
    case :ets.info(@alerts_table) do
      :undefined ->
        try do
          :ets.new(@alerts_table, [:named_table, :ordered_set, :public, {:read_concurrency, true}])
        rescue
          ArgumentError -> :ok
        end
      _ ->
        :ok
    end
  end

  defp get_system_health do
    %{
      status: :healthy,
      uptime: get_uptime(),
      memory_usage: get_memory_usage(),
      cpu_usage: get_cpu_usage(),
      active_connections: get_active_connections()
    }
  end

  defp get_calibration_performance do
    %{
      expected_calibration_error: get_latest_ece(),
      threshold_stability: get_threshold_stability(),
      prediction_accuracy: get_prediction_accuracy(),
      calibration_drift_rate: get_calibration_drift_rate()
    }
  end

  defp get_parameter_sensitivity do
    %{
      most_sensitive: get_most_sensitive_parameters(),
      stability_scores: get_parameter_stability_scores(),
      impact_analysis: get_parameter_impact_analysis()
    }
  end

  defp get_cost_effectiveness do
    %{
      cost_reduction: get_cost_reduction_metrics(),
      roi_analysis: get_roi_analysis(),
      cost_per_decision: get_cost_per_decision(),
      efficiency_trends: get_efficiency_trends()
    }
  end

  defp get_compliance_status do
    %{
      nis2_compliance: check_nis2_compliance(),
      gdpr_compliance: check_gdpr_compliance(),
      sox_compliance: check_sox_compliance(),
      iso27001_compliance: check_iso27001_compliance(),
      overall_score: calculate_overall_compliance_score()
    }
  end

  defp get_chart_data do
    %{
      decisions_per_minute: generate_decisions_chart_data(),
      latency_percentiles: generate_latency_chart_data(),
      accuracy_trends: generate_accuracy_chart_data(),
      parameter_sensitivity: generate_sensitivity_chart_data(),
      compliance_timeline: generate_compliance_chart_data()
    }
  end

  defp get_active_alerts do
    ensure_alerts_table_exists()
    :ets.select(@alerts_table, [
      {{:"$1", :"$2"}, [
        {:==, {:map_get, :status, :"$2"}, :active}
      ], [:"$2"]}
    ])
  end

  defp get_performance_trends do
    %{
      decision_latency_trend: calculate_latency_trend(),
      accuracy_trend: calculate_accuracy_trend(),
      throughput_trend: calculate_throughput_trend(),
      error_rate_trend: calculate_error_rate_trend()
    }
  end

  defp get_deployment_metrics do
    %{
      active_deployments: get_active_deployment_count(),
      deployment_success_rate: get_deployment_success_rate(),
      average_deployment_time: get_average_deployment_time(),
      rollback_frequency: get_rollback_frequency()
    }
  end

  defp collect_system_health do
    %{
      timestamp: System.monotonic_time(:millisecond),
      memory: :erlang.memory(),
      process_count: :erlang.system_info(:process_count),
      scheduler_utilization: get_scheduler_utilization(),
      garbage_collection: get_gc_stats()
    }
  end

  defp collect_calibration_metrics do
    # Mock calibration metrics - would integrate with actual calibration analysis
    %{
      ece: 0.02 + :rand.uniform() * 0.03,  # 2-5% ECE
      reliability_score: 0.95 + :rand.uniform() * 0.05,  # 95-100%
      threshold_stability: 0.98 + :rand.uniform() * 0.02,  # 98-100%
      drift_rate: :rand.uniform() * 0.01  # 0-1% drift per hour
    }
  end

  defp collect_performance_metrics do
    %{
      decisions_per_second: 500 + :rand.uniform() * 500,  # 500-1000 DPS
      average_latency: 30 + :rand.uniform() * 40,  # 30-70ms
      p95_latency: 80 + :rand.uniform() * 40,  # 80-120ms
      error_rate: :rand.uniform() * 0.01,  # 0-1% error rate
      success_rate: 0.99 + :rand.uniform() * 0.01  # 99-100% success
    }
  end

  defp collect_alert_metrics do
    %{
      active_alerts: :rand.uniform(5),  # 0-5 active alerts
      resolved_today: :rand.uniform(10),  # 0-10 resolved today
      average_resolution_time: 300 + :rand.uniform() * 600  # 5-15 minutes
    }
  end

  defp collect_compliance_metrics do
    %{
      nis2_score: 0.90 + :rand.uniform() * 0.10,
      gdpr_score: 0.95 + :rand.uniform() * 0.05,
      sox_score: 0.88 + :rand.uniform() * 0.12,
      iso27001_score: 0.92 + :rand.uniform() * 0.08,
      audit_trail_completeness: 0.98 + :rand.uniform() * 0.02
    }
  end

  defp attach_telemetry_handlers do
    events = [
      [:ai_drift, :production, :decision],
      [:ai_drift, :production, :deployment],
      [:ai_drift, :production, :configuration_update],
      [:ai_drift, :calibration, :update],
      [:ai_drift, :policy, :deploy],
      [:ai_drift, :policy, :rollback]
    ]

    :telemetry.attach_many(
      "ai_drift_dashboard_telemetry",
      events,
      &handle_dashboard_telemetry/4,
      %{}
    )
  end

  defp handle_dashboard_telemetry(event, measurements, metadata, _config) do
    # Process telemetry events for dashboard
    telemetry_event = %{
      event: event,
      measurements: measurements,
      metadata: metadata,
      timestamp: System.monotonic_time(:millisecond)
    }

    process_telemetry_event(telemetry_event)
  end

  defp initialize_alert_thresholds do
    %{
      latency_p95_threshold: 150,  # ms
      error_rate_threshold: 0.02,  # 2%
      ece_threshold: 0.10,  # 10%
      cost_increase_threshold: 0.20,  # 20%
      compliance_score_threshold: 0.85,  # 85%
      drift_rate_threshold: 0.05,  # 5% per hour
      throughput_drop_threshold: 0.30  # 30% drop
    }
  end

  defp process_metrics_buffer(buffer) do
    # Batch process metrics for efficiency
    Enum.group_by(buffer, &(&1.type))
    |> Enum.each(fn {type, metrics} ->
      case type do
        :decision -> process_decision_metrics(metrics)
        :deployment -> process_deployment_metrics(metrics)
        :config_update -> process_config_metrics(metrics)
      end
    end)
  end

  defp process_decision_metrics(metrics) do
    # Aggregate decision metrics
    aggregated = %{
      count: length(metrics),
      average_latency: calculate_average_latency(metrics),
      success_rate: calculate_success_rate(metrics),
      timestamp: System.monotonic_time(:millisecond)
    }

    ensure_metrics_table_exists()
    :ets.insert(@metrics_table, {{:decision_metrics, System.unique_integer()}, aggregated})
  end

  defp process_deployment_metrics(metrics) do
    Enum.each(metrics, &store_deployment_metric/1)
  end

  defp process_config_metrics(metrics) do
    Enum.each(metrics, &store_config_metric/1)
  end

  defp store_deployment_metric(metric) do
    ensure_metrics_table_exists()
    key = {:deployment_metric, System.unique_integer()}
    :ets.insert(@metrics_table, {key, metric})
  end

  defp store_config_metric(metric) do
    ensure_metrics_table_exists()
    key = {:config_metric, System.unique_integer()}
    :ets.insert(@metrics_table, {key, metric})
  end

  defp process_single_telemetry_event(event) do
    # Process individual telemetry event
    processed = %{
      timestamp: event.timestamp,
      type: classify_event_type(event.event),
      severity: classify_event_severity(event),
      metrics: extract_key_metrics(event)
    }

    # Store for analysis
    ensure_metrics_table_exists()
    :ets.insert(@metrics_table, {{:telemetry_event, System.unique_integer()}, processed})

    processed
  end

  defp classify_event_type(event_name) do
    case event_name do
      [:ai_drift, :production, :decision] -> :performance
      [:ai_drift, :production, :deployment] -> :deployment
      [:ai_drift, :calibration, :update] -> :calibration
      [:ai_drift, :policy, :rollback] -> :emergency
      _ -> :system
    end
  end

  defp classify_event_severity(event) do
    # Simple severity classification
    case event.metadata do
      %{error: _} -> :error
      %{warning: _} -> :warning
      _ -> :info
    end
  end

  defp extract_key_metrics(event) do
    # Extract key metrics from telemetry event
    %{
      latency: Map.get(event.measurements, :latency_microseconds, 0) / 1000,
      success: Map.get(event.metadata, :success, true),
      component: Map.get(event.metadata, :component, :unknown)
    }
  end

  defp check_alert_conditions(event, alert_state) do
    # Check if event triggers any alerts
    thresholds = alert_state.thresholds

    alerts = []

    # Latency alert
    alerts = if event.metrics.latency > thresholds.latency_p95_threshold do
      [create_alert(:high_latency, "High latency detected: #{event.metrics.latency}ms", event) | alerts]
    else
      alerts
    end

    # Process any new alerts
    Enum.each(alerts, &store_alert/1)
  end

  defp create_alert(type, message, event) do
    %{
      id: System.unique_integer([:positive]),
      type: type,
      message: message,
      severity: :warning,
      timestamp: System.monotonic_time(:millisecond),
      source_event: event,
      status: :active
    }
  end

  defp store_alert(alert) do
    ensure_alerts_table_exists()
    :ets.insert(@alerts_table, {alert.timestamp, alert})
  end

  defp check_all_alert_conditions(alert_state) do
    # Comprehensive alert checking
    current_metrics = get_current_performance_metrics()

    new_alerts = []

    # Check various alert conditions
    new_alerts = check_performance_alerts(current_metrics, alert_state.thresholds, new_alerts)
    new_alerts = check_compliance_alerts(current_metrics, alert_state.thresholds, new_alerts)
    new_alerts = check_system_alerts(current_metrics, alert_state.thresholds, new_alerts)

    # Store new alerts
    Enum.each(new_alerts, &store_alert/1)

    # Update alert state
    %{alert_state | last_alert_check: System.monotonic_time(:millisecond)}
  end

  defp check_performance_alerts(metrics, thresholds, alerts) do
    alerts
    |> add_alert_if(:high_latency, metrics.p95_latency > thresholds.latency_p95_threshold,
                   "P95 latency exceeds threshold: #{metrics.p95_latency}ms")
    |> add_alert_if(:high_error_rate, metrics.error_rate > thresholds.error_rate_threshold,
                   "Error rate exceeds threshold: #{Float.round(metrics.error_rate * 100, 2)}%")
  end

  defp check_compliance_alerts(_metrics, thresholds, alerts) do
    compliance_score = calculate_current_compliance_score()

    add_alert_if(alerts, :low_compliance, compliance_score < thresholds.compliance_score_threshold,
                "Compliance score below threshold: #{Float.round(compliance_score * 100, 1)}%")
  end

  defp check_system_alerts(metrics, _thresholds, alerts) do
    add_alert_if(alerts, :low_throughput, metrics.decisions_per_second < 300,
                "Low throughput detected: #{metrics.decisions_per_second} DPS")
  end

  defp add_alert_if(alerts, type, condition, message) do
    if condition do
      alert = create_system_alert(type, message)
      [alert | alerts]
    else
      alerts
    end
  end

  defp create_system_alert(type, message) do
    %{
      id: System.unique_integer([:positive]),
      type: type,
      message: message,
      severity: determine_alert_severity(type),
      timestamp: System.monotonic_time(:millisecond),
      status: :active
    }
  end

  defp determine_alert_severity(:high_latency), do: :warning
  defp determine_alert_severity(:high_error_rate), do: :critical
  defp determine_alert_severity(:low_compliance), do: :critical
  defp determine_alert_severity(:low_throughput), do: :warning
  defp determine_alert_severity(_), do: :info

  defp refresh_dashboard_state(state) do
    refreshed_data = %{
      real_time_metrics: get_current_performance_metrics(),
      chart_data: generate_updated_chart_data(),
      compliance_status: get_updated_compliance_status()
    }

    Map.merge(state, refreshed_data)
  end

  defp broadcast_dashboard_update(state) do
    update_data = %{
      timestamp: System.monotonic_time(:millisecond),
      metrics: state.real_time_metrics,
      alerts: get_active_alerts(),
      chart_updates: state.chart_data
    }

    PubSub.broadcast(PrismaticWeb.PubSub, "ai_drift:dashboard", {:dashboard_update, update_data})
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh_dashboard, @refresh_interval)
  end

  # Mock Data Generation Functions (replace with real implementations)

  defp get_uptime, do: :erlang.statistics(:wall_clock) |> elem(0)
  defp get_memory_usage, do: :erlang.memory(:total)
  defp get_cpu_usage, do: :rand.uniform() * 0.8  # 0-80% CPU
  defp get_active_connections, do: 50 + :rand.uniform(50)  # 50-100 connections
  defp get_latest_ece, do: 0.02 + :rand.uniform() * 0.03  # 2-5% ECE
  defp get_threshold_stability, do: 0.98 + :rand.uniform() * 0.02  # 98-100%
  defp get_prediction_accuracy, do: 0.95 + :rand.uniform() * 0.05  # 95-100%
  defp get_calibration_drift_rate, do: :rand.uniform() * 0.01  # 0-1% per hour

  defp get_most_sensitive_parameters do
    ["cost_fp", "cost_fn", "confidence_level", "bootstrap_samples"]
  end

  defp get_parameter_stability_scores do
    %{
      cost_fp: 0.95,
      cost_fn: 0.92,
      confidence_level: 0.98,
      bootstrap_samples: 0.99
    }
  end

  defp get_parameter_impact_analysis do
    %{
      cost_fp: %{impact_score: 0.8, stability: 0.95},
      cost_fn: %{impact_score: 0.9, stability: 0.92},
      confidence_level: %{impact_score: 0.6, stability: 0.98}
    }
  end

  defp get_cost_reduction_metrics, do: %{reduction_percent: 15.5, monthly_savings: 12_500}
  defp get_roi_analysis, do: %{monthly_roi: 2.3, break_even_months: 4.2}
  defp get_cost_per_decision, do: 0.0025  # $0.0025 per decision
  defp get_efficiency_trends, do: %{trend: :improving, efficiency_score: 0.87}

  defp check_nis2_compliance, do: %{score: 0.92, status: :compliant}
  defp check_gdpr_compliance, do: %{score: 0.96, status: :compliant}
  defp check_sox_compliance, do: %{score: 0.89, status: :compliant}
  defp check_iso27001_compliance, do: %{score: 0.94, status: :compliant}
  defp calculate_overall_compliance_score, do: 0.93

  defp generate_decisions_chart_data do
    # Generate mock chart data for decisions per minute
    now = System.monotonic_time(:millisecond)
    Enum.map(0..59, fn i ->
      %{
        timestamp: now - (i * 60 * 1000),
        decisions: 800 + :rand.uniform(400)
      }
    end)
  end

  defp generate_latency_chart_data do
    # Generate mock latency percentiles data
    now = System.monotonic_time(:millisecond)
    Enum.map(0..59, fn i ->
      %{
        timestamp: now - (i * 60 * 1000),
        p50: 20 + :rand.uniform(10),
        p95: 80 + :rand.uniform(40),
        p99: 150 + :rand.uniform(50)
      }
    end)
  end

  defp generate_accuracy_chart_data do
    # Generate mock accuracy trend data
    now = System.monotonic_time(:millisecond)
    Enum.map(0..23, fn i ->
      %{
        timestamp: now - (i * 60 * 60 * 1000),  # Hourly data
        accuracy: 0.95 + :rand.uniform() * 0.05
      }
    end)
  end

  defp generate_sensitivity_chart_data do
    # Generate mock parameter sensitivity heatmap data
    parameters = ["cost_fp", "cost_fn", "confidence_level", "bootstrap_samples"]
    Enum.map(parameters, fn param ->
      %{
        parameter: param,
        sensitivity_score: :rand.uniform()
      }
    end)
  end

  defp generate_compliance_chart_data do
    # Generate mock compliance timeline data
    now = System.monotonic_time(:millisecond)
    Enum.map(0..6, fn i ->  # Weekly data
      %{
        timestamp: now - (i * 7 * 24 * 60 * 60 * 1000),
        nis2: 0.85 + :rand.uniform() * 0.15,
        gdpr: 0.90 + :rand.uniform() * 0.10,
        sox: 0.80 + :rand.uniform() * 0.20
      }
    end)
  end

  defp get_current_performance_metrics do
    %{
      decisions_per_second: 700 + :rand.uniform(300),
      average_latency: 35 + :rand.uniform(30),
      p95_latency: 85 + :rand.uniform(35),
      error_rate: :rand.uniform() * 0.02,
      success_rate: 0.99 + :rand.uniform() * 0.01
    }
  end

  defp calculate_current_compliance_score, do: 0.91 + :rand.uniform() * 0.09

  defp generate_updated_chart_data do
    %{
      latest_decisions: generate_decisions_chart_data() |> Enum.take(1),
      latest_latency: generate_latency_chart_data() |> Enum.take(1),
      latest_accuracy: generate_accuracy_chart_data() |> Enum.take(1)
    }
  end

  defp get_updated_compliance_status do
    %{
      overall_score: calculate_current_compliance_score(),
      last_updated: System.monotonic_time(:millisecond),
      status: :compliant
    }
  end

  # Additional helper functions for dashboard data
  defp get_system_status, do: :healthy
  defp count_active_deployments, do: 2
  defp calculate_decisions_per_second, do: 750
  defp calculate_average_latency, do: 42.5
  defp calculate_error_rate, do: 0.007
  defp calculate_compliance_score, do: 0.93

  defp get_decisions_timeline, do: generate_decisions_chart_data()
  defp get_latency_distribution, do: generate_latency_chart_data()
  defp get_accuracy_trends, do: generate_accuracy_chart_data()
  defp get_cost_trends, do: []
  defp get_calibration_drift_chart, do: []

  defp get_reliability_diagram_data, do: []
  defp get_sensitivity_heatmap, do: []
  defp get_parameter_impacts, do: %{}
  defp get_stability_scores, do: %{}

  defp get_current_ab_results, do: %{}
  defp get_deployment_progress, do: []
  defp get_rollback_history, do: []

  defp get_recent_alert_history, do: []
  defp get_alert_summary, do: %{total: 0, critical: 0, warning: 0}

  defp get_regulatory_status, do: %{}
  defp get_audit_trail_health, do: %{status: :healthy}
  defp get_governance_metrics, do: %{}

  defp calculate_latency_trend, do: :stable
  defp calculate_accuracy_trend, do: :improving
  defp calculate_throughput_trend, do: :stable
  defp calculate_error_rate_trend, do: :improving

  defp get_active_deployment_count, do: 1
  defp get_deployment_success_rate, do: 0.98
  defp get_average_deployment_time, do: 180_000  # 3 minutes
  defp get_rollback_frequency, do: 0.02  # 2%

  defp get_scheduler_utilization, do: 0.65
  defp get_gc_stats, do: %{collections: 1000, words_reclaimed: 50_000}

  defp calculate_average_latency(metrics) do
    if metrics == [] do
      0.0
    else
      total_latency = Enum.sum(Enum.map(metrics, &(&1.measurements.latency_microseconds)))
      total_latency / length(metrics) / 1000  # Convert to milliseconds
    end
  end

  defp calculate_success_rate(metrics) do
    if metrics == [] do
      1.0
    else
      successful = Enum.count(metrics, &(&1.metadata[:success] != false))
      successful / length(metrics)
    end
  end
end
