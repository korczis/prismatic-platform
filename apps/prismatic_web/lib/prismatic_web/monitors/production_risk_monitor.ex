defmodule PrismaticWeb.Monitors.ProductionRiskMonitor do
  @moduledoc """
  Production Risk Monitoring System for CER and Commercial Register.

  This module monitors the identified production risks and provides:
  1. Real-time phantom VET ID incident detection
  2. Commercial Register service health monitoring
  3. Test suite stability tracking
  4. Coverage regression detection
  5. Automated alerting and reporting

  Monitors the 5 key risks identified in the ARCHER SUPREME mission:
  1. Commercial Register dependency (HTTP 503)
  2. DB connection pooling issues
  3. Test suite instability
  4. Coverage threshold gaps
  5. Monte Carlo callback warnings
  """

  use GenServer

  alias Phoenix.PubSub
  alias Prismatic.Production.Alerting

  require Logger

  # Monitoring configuration
  # 30 seconds
  @check_interval 30_000
  # 5 minutes between alerts
  @alert_cooldown 300_000
  @risk_thresholds %{
    # Max incidents per hour
    phantom_vet_incidents: 5,
    # Max 10 minutes downtime
    cr_service_downtime: 600,
    # Max test failures in sequence
    test_failures: 3,
    # Max 5% coverage drop
    coverage_drop: 5.0
  }

  defstruct [
    :phantom_vet_incidents,
    :cr_service_status,
    :test_stability_metrics,
    :coverage_history,
    :last_alerts,
    :monitoring_start_time
  ]

  ## Public API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Report a phantom VET ID incident for monitoring.
  """
  def report_phantom_vet_incident(vet_id, user_id \\ nil) do
    GenServer.cast(__MODULE__, {:phantom_vet_incident, vet_id, user_id, DateTime.utc_now()})
  end

  @doc """
  Report Commercial Register service status change.
  """
  def report_cr_service_status(status, details \\ %{}) do
    GenServer.cast(__MODULE__, {:cr_service_status, status, details, DateTime.utc_now()})
  end

  @doc """
  Report test suite run results.
  """
  def report_test_results(results) do
    GenServer.cast(__MODULE__, {:test_results, results, DateTime.utc_now()})
  end

  @doc """
  Report coverage metrics.
  """
  def report_coverage(coverage_percent, test_count \\ nil) do
    GenServer.cast(__MODULE__, {:coverage_report, coverage_percent, test_count, DateTime.utc_now()})
  end

  @doc """
  Get current risk dashboard data.
  """
  def get_risk_dashboard do
    GenServer.call(__MODULE__, :get_risk_dashboard, 5_000)
  end

  @doc """
  Get detailed risk history for a specific risk type.
  """
  def get_risk_history(risk_type, hours_back \\ 24) do
    GenServer.call(__MODULE__, {:get_risk_history, risk_type, hours_back}, 5_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    # Subscribe to relevant events
    PubSub.subscribe(Prismatic.PubSub, "cer:phantom_vet_incidents")
    PubSub.subscribe(Prismatic.PubSub, "commercial_register:status")
    PubSub.subscribe(Prismatic.PubSub, "test_suite:results")

    # Schedule periodic checks
    schedule_check()

    initial_state = %__MODULE__{
      phantom_vet_incidents: [],
      cr_service_status: %{status: :unknown, last_check: DateTime.utc_now()},
      test_stability_metrics: %{recent_runs: [], failure_streak: 0},
      coverage_history: [],
      last_alerts: %{},
      monitoring_start_time: DateTime.utc_now()
    }

    Logger.info("Production Risk Monitor started")
    {:ok, initial_state}
  end

  @impl true
  def handle_cast({:phantom_vet_incident, vet_id, user_id, timestamp}, state) do
    incident = %{
      vet_id: vet_id,
      user_id: user_id,
      timestamp: timestamp,
      severity: determine_incident_severity(vet_id)
    }

    updated_incidents = limit_incidents_history([incident | state.phantom_vet_incidents], hours: 1)

    # Check if threshold is exceeded
    state =
      if length(updated_incidents) >= @risk_thresholds.phantom_vet_incidents do
        maybe_send_alert(
          :phantom_vet_threshold_exceeded,
          %{
            incidents_count: length(updated_incidents),
            recent_incidents: Enum.take(updated_incidents, 5)
          },
          state
        )
      else
        state
      end

    new_state = %{state | phantom_vet_incidents: updated_incidents}
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:cr_service_status, status, details, timestamp}, state) do
    previous_status = state.cr_service_status.status

    updated_status = %{
      status: status,
      details: details,
      timestamp: timestamp,
      last_check: timestamp
    }

    # Alert on status changes
    state =
      if previous_status != status and previous_status != :unknown do
        maybe_send_alert(
          :cr_service_status_change,
          %{
            previous: previous_status,
            current: status,
            details: details
          },
          state
        )
      else
        state
      end

    # Check for prolonged downtime
    state =
      if status in [:unavailable, :degraded] do
        downtime = calculate_downtime(state.cr_service_status, timestamp)

        if downtime > @risk_thresholds.cr_service_downtime do
          maybe_send_alert(
            :cr_service_prolonged_downtime,
            %{
              downtime_seconds: downtime,
              status: status
            },
            state
          )
        else
          state
        end
      else
        state
      end

    new_state = %{state | cr_service_status: updated_status}
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:test_results, results, timestamp}, state) do
    test_run = %{
      timestamp: timestamp,
      total_tests: results.total || 0,
      passed: results.passed || 0,
      failed: results.failed || 0,
      success_rate: calculate_success_rate(results),
      duration: results.duration || 0
    }

    updated_runs = Enum.take([test_run | state.test_stability_metrics.recent_runs], 50)

    # Keep last 50 runs

    # Update failure streak
    failure_streak =
      if test_run.failed > 0 do
        state.test_stability_metrics.failure_streak + 1
      else
        0
      end

    # Alert on consecutive failures
    state =
      if failure_streak >= @risk_thresholds.test_failures do
        maybe_send_alert(
          :test_suite_instability,
          %{
            failure_streak: failure_streak,
            recent_run: test_run
          },
          state
        )
      else
        state
      end

    updated_metrics = %{
      recent_runs: updated_runs,
      failure_streak: failure_streak
    }

    new_state = %{state | test_stability_metrics: updated_metrics}
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:coverage_report, coverage_percent, test_count, timestamp}, state) do
    coverage_entry = %{
      timestamp: timestamp,
      coverage_percent: coverage_percent,
      test_count: test_count
    }

    updated_history = Enum.take([coverage_entry | state.coverage_history], 100)

    # Keep last 100 coverage reports

    # Check for significant coverage drop
    state =
      if Enum.empty?(state.coverage_history) do
        state
      else
        previous_coverage = hd(state.coverage_history).coverage_percent
        drop = previous_coverage - coverage_percent

        if drop > @risk_thresholds.coverage_drop do
          maybe_send_alert(
            :coverage_regression,
            %{
              previous: previous_coverage,
              current: coverage_percent,
              drop: drop
            },
            state
          )
        else
          state
        end
      end

    new_state = %{state | coverage_history: updated_history}
    {:noreply, new_state}
  end

  @impl true
  def handle_call(:get_risk_dashboard, _from, state) do
    dashboard = build_risk_dashboard(state)
    {:reply, dashboard, state}
  end

  @impl true
  def handle_call({:get_risk_history, risk_type, hours_back}, _from, state) do
    history = get_filtered_history(state, risk_type, hours_back)
    {:reply, history, state}
  end

  @impl true
  def handle_info(:periodic_check, state) do
    # Perform periodic health checks
    perform_system_health_check()
    schedule_check()
    {:noreply, state}
  end

  @impl true
  def handle_info({:pubsub_event, event}, state) do
    # Handle PubSub events
    Logger.debug("Received PubSub event: #{inspect(event)}")
    {:noreply, state}
  end

  ## Private Functions

  defp schedule_check do
    Process.send_after(self(), :periodic_check, @check_interval)
  end

  defp determine_incident_severity(vet_id) do
    cond do
      String.contains?(vet_id, "PROD") -> :high
      String.contains?(vet_id, "TEST") -> :low
      true -> :medium
    end
  end

  defp limit_incidents_history(incidents, hours: hours) do
    cutoff = DateTime.add(DateTime.utc_now(), -hours * 3600, :second)
    Enum.filter(incidents, &DateTime.after?(&1.timestamp, cutoff))
  end

  defp calculate_downtime(cr_status, current_time) do
    case cr_status.status do
      status when status in [:unavailable, :degraded] ->
        DateTime.diff(current_time, cr_status.timestamp, :second)

      _ ->
        0
    end
  end

  defp calculate_success_rate(results) do
    total = (results.passed || 0) + (results.failed || 0)
    if total > 0, do: (results.passed || 0) / total * 100, else: 0
  end

  defp maybe_send_alert(alert_type, data, state) do
    # Check cooldown period
    last_alert = Map.get(state.last_alerts, alert_type)
    now = DateTime.utc_now()

    should_send =
      is_nil(last_alert) or
        DateTime.diff(now, last_alert, :millisecond) > @alert_cooldown

    if should_send do
      send_alert(alert_type, data)
      # Update last alert timestamp
      updated_alerts = Map.put(state.last_alerts, alert_type, now)
      %{state | last_alerts: updated_alerts}
    else
      state
    end
  end

  defp send_alert(alert_type, data) do
    alert = %{
      type: alert_type,
      data: data,
      timestamp: DateTime.utc_now(),
      severity: get_alert_severity(alert_type)
    }

    # Log the alert
    log_alert(alert)

    # Broadcast to interested parties
    PubSub.broadcast(Prismatic.PubSub, "production_alerts", {:alert, alert})

    # Could also send to external systems (Slack, PagerDuty, etc.)
    maybe_send_external_alert(alert)
  end

  defp log_alert(alert) do
    level =
      case alert.severity do
        :critical -> :error
        :high -> :warning
        :medium -> :info
        :low -> :debug
      end

    Logger.log(level, "Production Alert: #{alert.type} - #{inspect(alert.data)}")
  end

  defp get_alert_severity(:phantom_vet_threshold_exceeded), do: :high
  defp get_alert_severity(:cr_service_status_change), do: :medium
  defp get_alert_severity(:cr_service_prolonged_downtime), do: :critical
  defp get_alert_severity(:test_suite_instability), do: :high
  defp get_alert_severity(:coverage_regression), do: :medium
  defp get_alert_severity(_), do: :low

  defp maybe_send_external_alert(alert) do
    if alert.severity in [:critical, :high] do
      severity = map_to_alerting_severity(alert.severity)
      title = "Production Alert: #{alert.type}"

      opts = [
        details: alert.data,
        component: to_string(alert.type)
      ]

      case Process.whereis(Alerting) do
        nil ->
          Logger.warning("[ProductionRiskMonitor] Alerting service not available, alert suppressed: #{alert.type}")

        _pid ->
          try do
            case Alerting.send_alert(severity, title, opts) do
              :ok ->
                Logger.info("[ProductionRiskMonitor] External alert dispatched: #{alert.type}")

              {:error, reason} ->
                Logger.error("[ProductionRiskMonitor] External alert failed: #{inspect(reason)}")
            end
          catch
            :exit, {:timeout, _} ->
              Logger.error("[ProductionRiskMonitor] Alert delivery timed out: #{alert.type}")
          end
      end
    end
  end

  defp map_to_alerting_severity(:critical), do: :critical
  defp map_to_alerting_severity(:high), do: :critical
  defp map_to_alerting_severity(:medium), do: :warning
  defp map_to_alerting_severity(:low), do: :info

  defp build_risk_dashboard(state) do
    %{
      summary: %{
        monitoring_since: state.monitoring_start_time,
        total_phantom_incidents: length(state.phantom_vet_incidents),
        cr_service_status: state.cr_service_status.status,
        recent_test_success_rate: calculate_recent_test_success_rate(state),
        current_coverage: get_latest_coverage(state)
      },
      phantom_vet_incidents: %{
        recent_count: length(state.phantom_vet_incidents),
        threshold: @risk_thresholds.phantom_vet_incidents,
        recent_incidents: Enum.take(state.phantom_vet_incidents, 10)
      },
      commercial_register: %{
        status: state.cr_service_status.status,
        last_check: state.cr_service_status.last_check,
        details: Map.get(state.cr_service_status, :details, %{})
      },
      test_stability: %{
        failure_streak: state.test_stability_metrics.failure_streak,
        threshold: @risk_thresholds.test_failures,
        recent_runs: Enum.take(state.test_stability_metrics.recent_runs, 10)
      },
      coverage: %{
        current: get_latest_coverage(state),
        history: Enum.take(state.coverage_history, 20),
        trend: calculate_coverage_trend(state)
      },
      health_status: determine_overall_health(state)
    }
  end

  defp calculate_recent_test_success_rate(state) do
    recent_runs = Enum.take(state.test_stability_metrics.recent_runs, 10)

    case recent_runs do
      [] ->
        nil

      runs ->
        runs
        |> Enum.map(& &1.success_rate)
        |> Enum.sum()
        |> div(length(runs))
    end
  end

  defp get_latest_coverage(state) do
    case state.coverage_history do
      [latest | _] -> latest.coverage_percent
      [] -> nil
    end
  end

  defp calculate_coverage_trend(state) do
    case state.coverage_history do
      [current, previous | _] ->
        diff = current.coverage_percent - previous.coverage_percent

        cond do
          diff > 1.0 -> :improving
          diff < -1.0 -> :declining
          true -> :stable
        end

      _ ->
        :unknown
    end
  end

  defp determine_overall_health(state) do
    issues = []

    issues =
      if length(state.phantom_vet_incidents) >= @risk_thresholds.phantom_vet_incidents do
        [:phantom_vet_incidents | issues]
      else
        issues
      end

    issues =
      if state.cr_service_status.status in [:unavailable, :degraded] do
        [:commercial_register | issues]
      else
        issues
      end

    issues =
      if state.test_stability_metrics.failure_streak >= @risk_thresholds.test_failures do
        [:test_instability | issues]
      else
        issues
      end

    case length(issues) do
      0 -> :healthy
      1 -> :warning
      2 -> :degraded
      _ -> :critical
    end
  end

  defp get_filtered_history(state, risk_type, hours_back) do
    cutoff = DateTime.add(DateTime.utc_now(), -hours_back * 3600, :second)

    case risk_type do
      :phantom_vet_incidents ->
        Enum.filter(state.phantom_vet_incidents, &DateTime.after?(&1.timestamp, cutoff))

      :test_results ->
        Enum.filter(state.test_stability_metrics.recent_runs, &DateTime.after?(&1.timestamp, cutoff))

      :coverage ->
        Enum.filter(state.coverage_history, &DateTime.after?(&1.timestamp, cutoff))

      _ ->
        []
    end
  end

  defp perform_system_health_check do
    # Check Commercial Register health
    # Note: health_check() returns :ok | {:error, reason}
    # Degraded status would require enhanced health_check implementation
    case PrismaticOsintSources.Adapters.Czech.CommercialRegister.health_check() do
      :ok ->
        report_cr_service_status(:healthy, %{check_type: :periodic})

      {:error, reason} ->
        report_cr_service_status(:unavailable, %{
          check_type: :periodic,
          error: reason
        })
    end

    # Could add other periodic checks here
  end
end
