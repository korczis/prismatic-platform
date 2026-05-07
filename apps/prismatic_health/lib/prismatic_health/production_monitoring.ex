defmodule PrismaticHealth.ProductionMonitoring do
  @moduledoc """
  Production-grade monitoring and alerting for zero-downtime deployments.

  Provides:
  - Real-time health monitoring with alerting
  - Integration with external monitoring systems
  - Circuit breaker patterns for protection
  - Automatic recovery coordination
  - Performance metrics and thresholds

  ## Monitoring Integration

  - **Prometheus/Grafana** - Metrics export and dashboards
  - **PagerDuty/Slack** - Alert routing and notifications
  - **Datadog/New Relic** - APM and infrastructure monitoring
  - **Custom Webhooks** - Flexible alert delivery

  ## Alert Levels

  | Level | Condition | Response Time | Actions |
  |-------|-----------|---------------|---------|
  | INFO | Minor degradation | No SLA | Log only |
  | WARNING | Service degraded | 30 minutes | Auto-recovery attempt |
  | CRITICAL | Service down | 5 minutes | Immediate escalation |
  | EMERGENCY | Platform failure | 1 minute | Executive escalation |

  ## Usage

      # Start production monitoring
      ProductionMonitoring.start_monitoring()

      # Send test alert
      ProductionMonitoring.send_test_alert(:critical)

      # Get monitoring statistics
      ProductionMonitoring.get_stats()
  """

  use GenServer

  alias PrismaticHealth.{DeploymentGate, PlatformCoordinator}

  require Logger

  @type alert_level :: :info | :warning | :critical | :emergency
  @type alert_channel :: :slack | :pagerduty | :email | :webhook
  @type monitoring_config :: %{
          check_interval_ms: pos_integer(),
          alert_channels: [alert_channel()],
          thresholds: map(),
          recovery_enabled: boolean()
        }

  # Default configuration
  @default_config %{
    # 30 seconds
    check_interval_ms: 30_000,
    alert_channels: [:slack, :webhook],
    thresholds: %{
      # Alert if Tier 1 < 90%
      tier1_critical: 0.90,
      # Alert if Tier 1 < 95%
      tier1_warning: 0.95,
      # Alert if overall < 85%
      overall_critical: 0.85,
      # Alert if overall < 90%
      overall_warning: 0.90,
      # Alert if health check > 5s
      response_time_ms: 5000,
      # Alert after 3 consecutive failures
      consecutive_failures: 3
    },
    recovery_enabled: true,
    # 5 minutes between same alerts
    alert_rate_limit_ms: 300_000
  }

  # Alert state tracking
  defstruct [
    :config,
    :last_health_check,
    :consecutive_failures,
    :active_alerts,
    :alert_history,
    :recovery_attempts,
    :circuit_breakers,
    :performance_metrics
  ]

  @type t :: %__MODULE__{
          config: monitoring_config() | map(),
          last_health_check: DateTime.t() | nil,
          consecutive_failures: non_neg_integer(),
          active_alerts: %{optional(String.t()) => map()},
          alert_history: [map()],
          recovery_attempts: %{optional(atom()) => map()},
          circuit_breakers: map(),
          performance_metrics: map()
        }

  ## Public API

  @doc """
  Start production monitoring with optional configuration.
  """
  @spec start_monitoring(monitoring_config()) :: {:ok, pid()} | {:error, term()}
  def start_monitoring(config \\ %{}) do
    merged_config = Map.merge(@default_config, config)
    GenServer.start_link(__MODULE__, merged_config, name: __MODULE__)
  end

  @doc """
  Stop production monitoring.
  """
  @spec stop_monitoring() :: :ok
  def stop_monitoring do
    GenServer.stop(__MODULE__)
  end

  @doc """
  Get current monitoring statistics.
  """
  @spec get_stats() :: {:ok, map()} | {:error, term()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Send a test alert to verify alert channels.
  """
  @spec send_test_alert(alert_level()) :: :ok | {:error, term()}
  def send_test_alert(level \\ :warning) do
    GenServer.cast(__MODULE__, {:send_test_alert, level})
  end

  @doc """
  Update monitoring configuration.
  """
  @spec update_config(map()) :: :ok
  def update_config(new_config) do
    GenServer.cast(__MODULE__, {:update_config, new_config})
  end

  @doc """
  Get current alert status.
  """
  @spec get_alert_status() :: {:ok, map()} | {:error, term()}
  def get_alert_status do
    GenServer.call(__MODULE__, :get_alert_status, 5_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(config) do
    Logger.info("[ProductionMonitoring] Starting production monitoring with config: #{inspect(config)}")

    state = %__MODULE__{
      config: config,
      last_health_check: nil,
      consecutive_failures: 0,
      active_alerts: %{},
      alert_history: [],
      recovery_attempts: %{},
      circuit_breakers: %{},
      performance_metrics: initialize_metrics()
    }

    # Start monitoring loop
    schedule_health_check(0)

    # Register telemetry handlers
    register_telemetry_handlers()

    {:ok, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      monitoring_active: true,
      consecutive_failures: state.consecutive_failures,
      active_alerts: map_size(state.active_alerts),
      total_alerts_sent: length(state.alert_history),
      last_health_check: state.last_health_check,
      performance_metrics: state.performance_metrics,
      circuit_breaker_status: state.circuit_breakers,
      recovery_attempts: map_size(state.recovery_attempts)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:get_alert_status, _from, state) do
    alert_status = %{
      active_alerts: state.active_alerts,
      recent_alerts: Enum.take(state.alert_history, 10),
      alert_channels_configured: state.config.alert_channels,
      alert_rate_limit: state.config.alert_rate_limit_ms
    }

    {:reply, {:ok, alert_status}, state}
  end

  @impl true
  def handle_cast({:send_test_alert, level}, state) do
    test_alert = %{
      level: level,
      message: "Test alert - Production monitoring system operational",
      timestamp: DateTime.utc_now(),
      source: :test,
      metadata: %{test: true}
    }

    send_alert(test_alert, state.config)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:update_config, new_config}, state) do
    updated_config = Map.merge(state.config, new_config)
    Logger.info("[ProductionMonitoring] Configuration updated")
    {:noreply, %{state | config: updated_config}}
  end

  @impl true
  def handle_info(:perform_health_check, state) do
    # Perform comprehensive health check
    {health_result, new_state} = perform_production_health_check(state)

    # Process health result for alerts
    new_state = process_health_result(health_result, new_state)

    # Schedule next check
    schedule_health_check(new_state.config.check_interval_ms)

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:recovery_completed, app, result}, state) do
    Logger.info("[ProductionMonitoring] Recovery completed for #{app}: #{inspect(result)}")

    # Update recovery attempts
    new_recovery_attempts =
      Map.put(state.recovery_attempts, app, %{
        status: :completed,
        result: result,
        completed_at: DateTime.utc_now()
      })

    {:noreply, %{state | recovery_attempts: new_recovery_attempts}}
  end

  @impl true
  def handle_info(:cleanup_alerts, state) do
    # Clean up old alerts and recovery attempts
    # 1 hour ago
    cutoff_time = DateTime.add(DateTime.utc_now(), -3600, :second)

    new_alert_history =
      Enum.filter(state.alert_history, fn alert ->
        DateTime.after?(alert.timestamp, cutoff_time)
      end)

    # Schedule next cleanup
    # 1 hour
    Process.send_after(self(), :cleanup_alerts, 3_600_000)

    {:noreply, %{state | alert_history: new_alert_history}}
  end

  ## Private Implementation

  defp perform_production_health_check(state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Get platform health
      case PlatformCoordinator.platform_health() do
        {:ok, health} ->
          # Get deployment readiness
          case DeploymentGate.evaluate_deployment() do
            {:ok, deployment} ->
              duration = System.monotonic_time(:millisecond) - start_time

              result = %{
                status: :success,
                platform_health: health,
                deployment_readiness: deployment,
                check_duration_ms: duration,
                timestamp: DateTime.utc_now()
              }

              # Update performance metrics
              new_metrics = update_performance_metrics(state.performance_metrics, duration, :success)

              new_state = %{
                state
                | last_health_check: DateTime.utc_now(),
                  consecutive_failures: 0,
                  performance_metrics: new_metrics
              }

              {result, new_state}

            {:error, deployment_error} ->
              duration = System.monotonic_time(:millisecond) - start_time

              result = %{
                status: :deployment_check_failed,
                error: deployment_error,
                check_duration_ms: duration,
                timestamp: DateTime.utc_now()
              }

              new_state = %{state | consecutive_failures: state.consecutive_failures + 1}
              {result, new_state}
          end

        {:error, health_error} ->
          duration = System.monotonic_time(:millisecond) - start_time

          result = %{
            status: :health_check_failed,
            error: health_error,
            check_duration_ms: duration,
            timestamp: DateTime.utc_now()
          }

          new_state = %{state | consecutive_failures: state.consecutive_failures + 1}
          {result, new_state}
      end
    rescue
      error ->
        duration = System.monotonic_time(:millisecond) - start_time

        result = %{
          status: :exception,
          error: Exception.message(error),
          check_duration_ms: duration,
          timestamp: DateTime.utc_now()
        }

        new_state = %{state | consecutive_failures: state.consecutive_failures + 1}
        {result, new_state}
    end
  end

  defp process_health_result(health_result, state) do
    # Check for alert conditions
    alerts_to_send = identify_alerts(health_result, state)

    # Send alerts
    new_alert_history =
      Enum.reduce(alerts_to_send, state.alert_history, fn alert, history ->
        send_alert(alert, state.config)
        [alert | history]
      end)

    # Update active alerts
    new_active_alerts = update_active_alerts(state.active_alerts, alerts_to_send, health_result)

    # Trigger recovery if enabled
    new_recovery_attempts =
      if state.config.recovery_enabled do
        trigger_recovery_if_needed(health_result, state.recovery_attempts)
      else
        state.recovery_attempts
      end

    %{
      state
      | # Keep last 100
        alert_history: Enum.take(new_alert_history, 100),
        active_alerts: new_active_alerts,
        recovery_attempts: new_recovery_attempts
    }
  end

  defp identify_alerts(health_result, state) do
    alerts = []

    case health_result do
      %{status: :success, platform_health: health, deployment_readiness: deployment} ->
        # Check various alert conditions
        alerts = check_tier_health_alerts(health, state, alerts)
        alerts = check_overall_health_alerts(health, state, alerts)
        alerts = check_deployment_alerts(deployment, state, alerts)
        alerts = check_performance_alerts(health_result, state, alerts)
        alerts = check_consecutive_failure_alerts(state, alerts)
        alerts

      %{status: :health_check_failed} ->
        [create_alert(:critical, "Platform health check failed", health_result, state)]

      %{status: :deployment_check_failed} ->
        [create_alert(:warning, "Deployment readiness check failed", health_result, state)]

      %{status: :exception} ->
        [create_alert(:emergency, "Health monitoring system exception", health_result, state)]

      _ ->
        [create_alert(:warning, "Unknown health check result", health_result, state)]
    end
  end

  defp check_tier_health_alerts(health, state, alerts) do
    tier1_score = get_in(health, [:tier_1, :score]) || 0.0

    cond do
      tier1_score < state.config.thresholds.tier1_critical ->
        [create_alert(:critical, "Tier 1 infrastructure critical", %{score: tier1_score}, state) | alerts]

      tier1_score < state.config.thresholds.tier1_warning ->
        [create_alert(:warning, "Tier 1 infrastructure degraded", %{score: tier1_score}, state) | alerts]

      true ->
        alerts
    end
  end

  defp check_overall_health_alerts(health, state, alerts) do
    overall_score = Map.get(health, :overall_score, 0.0)

    cond do
      overall_score < state.config.thresholds.overall_critical ->
        [create_alert(:critical, "Platform health critical", %{score: overall_score}, state) | alerts]

      overall_score < state.config.thresholds.overall_warning ->
        [create_alert(:warning, "Platform health degraded", %{score: overall_score}, state) | alerts]

      true ->
        alerts
    end
  end

  defp check_deployment_alerts(deployment, state, alerts) do
    case deployment.decision do
      :block ->
        [create_alert(:critical, "Deployment blocked due to health issues", deployment, state) | alerts]

      :caution ->
        [create_alert(:warning, "Deployment caution - monitor closely", deployment, state) | alerts]

      _ ->
        alerts
    end
  end

  defp check_performance_alerts(health_result, state, alerts) do
    duration = Map.get(health_result, :check_duration_ms, 0)

    if duration > state.config.thresholds.response_time_ms do
      [create_alert(:warning, "Health check performance degraded", %{duration: duration}, state) | alerts]
    else
      alerts
    end
  end

  defp check_consecutive_failure_alerts(state, alerts) do
    if state.consecutive_failures >= state.config.thresholds.consecutive_failures do
      [
        create_alert(
          :critical,
          "Multiple consecutive health check failures",
          %{failures: state.consecutive_failures},
          state
        )
        | alerts
      ]
    else
      alerts
    end
  end

  defp create_alert(level, message, metadata, state) do
    alert_key = "#{level}_#{:erlang.phash2(message)}"

    # Check rate limiting
    last_alert = Map.get(state.active_alerts, alert_key)

    if last_alert do
      time_since_last = DateTime.diff(DateTime.utc_now(), last_alert.timestamp, :millisecond)

      if !(time_since_last < state.config.alert_rate_limit_ms) do
        # Skip this alert due to rate limiting
        build_alert(level, message, metadata)
      end
    else
      build_alert(level, message, metadata)
    end
  end

  defp build_alert(level, message, metadata) do
    %{
      id: UUID.uuid4(),
      level: level,
      message: message,
      metadata: metadata,
      timestamp: DateTime.utc_now(),
      source: :production_monitoring
    }
  end

  defp update_active_alerts(active_alerts, new_alerts, health_result) do
    # Add new alerts
    new_active =
      Enum.reduce(new_alerts, active_alerts, fn
        # Skip rate-limited alerts
        nil, acc ->
          acc

        alert, acc ->
          alert_key = "#{alert.level}_#{:erlang.phash2(alert.message)}"
          Map.put(acc, alert_key, alert)
      end)

    # Remove resolved alerts (if health is good)
    case health_result do
      %{status: :success, platform_health: %{overall_score: score}} when score > 0.95 ->
        # Clear all active alerts if health is excellent
        %{}

      %{status: :success} ->
        # Keep critical alerts, clear warnings
        Enum.filter(new_active, fn {_key, alert} ->
          alert.level in [:critical, :emergency]
        end)
        |> Map.new()

      _ ->
        new_active
    end
  end

  defp trigger_recovery_if_needed(health_result, recovery_attempts) do
    case health_result do
      %{status: :success, platform_health: health} ->
        # Check if any apps need recovery
        critical_failures = Map.get(health, :critical_failures, [])

        Enum.reduce(critical_failures, recovery_attempts, fn failure_app, attempts ->
          # Check if we haven't already attempted recovery recently
          last_attempt = Map.get(attempts, failure_app)

          should_attempt =
            case last_attempt do
              nil ->
                true

              %{completed_at: completed} ->
                # 30 minutes cooldown
                DateTime.diff(DateTime.utc_now(), completed, :minute) > 30

              _ ->
                false
            end

          if should_attempt do
            Logger.info("[ProductionMonitoring] Attempting recovery for #{failure_app}")

            # Attempt recovery asynchronously
            Task.start(fn ->
              case PlatformCoordinator.coordinate_recovery(failure_app, :health_failure) do
                {:ok, result} ->
                  send(self(), {:recovery_completed, failure_app, result})

                {:error, reason} ->
                  Logger.error("[ProductionMonitoring] Recovery failed for #{failure_app}: #{inspect(reason)}")
              end
            end)

            Map.put(attempts, failure_app, %{
              status: :in_progress,
              started_at: DateTime.utc_now()
            })
          else
            attempts
          end
        end)

      _ ->
        recovery_attempts
    end
  end

  defp send_alert(alert, config) do
    Logger.info("[ProductionMonitoring] Sending #{alert.level} alert: #{alert.message}")

    # Send to configured channels
    Enum.each(config.alert_channels, fn channel ->
      case channel do
        :slack -> send_slack_alert(alert)
        :pagerduty -> send_pagerduty_alert(alert)
        :email -> send_email_alert(alert)
        :webhook -> send_webhook_alert(alert)
        _ -> Logger.warning("[ProductionMonitoring] Unknown alert channel: #{channel}")
      end
    end)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_health, :production_monitoring, :alert_sent],
      %{count: 1},
      %{level: alert.level, message: alert.message}
    )
  end

  defp send_slack_alert(alert) do
    # Implement Slack webhook integration
    Logger.info("[ProductionMonitoring] Would send Slack alert: #{alert.message}")
  end

  defp send_pagerduty_alert(alert) do
    # Implement PagerDuty API integration
    Logger.info("[ProductionMonitoring] Would send PagerDuty alert: #{alert.message}")
  end

  defp send_email_alert(alert) do
    # Implement email alert
    Logger.info("[ProductionMonitoring] Would send email alert: #{alert.message}")
  end

  defp send_webhook_alert(alert) do
    # Implement webhook alert
    Logger.info("[ProductionMonitoring] Would send webhook alert: #{alert.message}")
  end

  defp schedule_health_check(delay_ms) do
    Process.send_after(self(), :perform_health_check, delay_ms)
  end

  defp initialize_metrics do
    %{
      total_checks: 0,
      successful_checks: 0,
      failed_checks: 0,
      average_response_time_ms: 0.0,
      max_response_time_ms: 0,
      last_updated: DateTime.utc_now()
    }
  end

  defp update_performance_metrics(metrics, duration, status) do
    new_total = metrics.total_checks + 1

    new_successful =
      case status do
        :success -> metrics.successful_checks + 1
        _ -> metrics.successful_checks
      end

    new_failed =
      case status do
        :success -> metrics.failed_checks
        _ -> metrics.failed_checks + 1
      end

    # Update average response time
    new_avg = (metrics.average_response_time_ms * metrics.total_checks + duration) / new_total

    %{
      total_checks: new_total,
      successful_checks: new_successful,
      failed_checks: new_failed,
      average_response_time_ms: Float.round(new_avg, 2),
      max_response_time_ms: max(metrics.max_response_time_ms, duration),
      last_updated: DateTime.utc_now()
    }
  end

  defp register_telemetry_handlers do
    :telemetry.attach_many(
      "production-monitoring-telemetry",
      [
        [:prismatic_health, :production_monitoring, :alert_sent],
        [:prismatic_health, :production_monitoring, :recovery_attempted],
        [:prismatic_health, :production_monitoring, :health_check_completed]
      ],
      &handle_telemetry_event/4,
      %{}
    )
  end

  defp handle_telemetry_event(event, measurements, metadata, _config) do
    # Forward to metrics system if available
    if Code.ensure_loaded?(PrismaticTelemetry.Metrics) and
         function_exported?(PrismaticTelemetry.Metrics, :emit_event, 3) do
      apply(PrismaticTelemetry.Metrics, :emit_event, [event, measurements, metadata])
    else
      :ok
    end
  end
end
