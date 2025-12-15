defmodule Prismatic.Autoevolve.ObserverInterface do
  @moduledoc """
  HUMAN OBSERVER INTERFACE
  =======================

  Human observer interface for monitoring and controlling autonomous evolution cycles.
  Implements observer pattern with emergency controls, audit visualization, and
  manual intervention capabilities.

  ## Design Philosophy

  - **Non-Intrusive Observation**: Human observes without interfering with autonomy
  - **Emergency Controls**: Kill-switch and override capabilities
  - **Transparent Operations**: Complete visibility into autonomous decisions
  - **Audit Trail**: Historical tracking of all autonomous actions
  - **Manual Intervention**: Override capability when needed

  ## Observer Capabilities

  **MONITORING**:
  - Real-time autonomous cycle status
  - Live evolution progress tracking
  - Quality metrics and trends
  - Performance and success rates

  **CONTROL**:
  - Emergency kill-switch activation
  - Pause/resume autonomous cycles
  - Configuration parameter adjustment
  - Manual issue prioritization override

  **ANALYSIS**:
  - Complete audit trail visualization
  - Success/failure pattern analysis
  - Quality improvement tracking
  - Resource utilization metrics
  """

  use GenServer
  require Logger

  alias Prismatic.Autoevolve.AutonomousEngine

  @type observer_state :: %{
          engine_pid: pid(),
          subscribed: boolean(),
          status_history: [map()],
          alerts: [map()],
          dashboard_config: map(),
          emergency_contacts: [String.t()]
        }

  @type dashboard_view :: %{
          current_status: map(),
          cycle_progress: map(),
          quality_trends: [map()],
          recent_activities: [map()],
          alerts: [map()],
          controls_available: [atom()]
        }

  # Dashboard update interval
  @dashboard_update_interval :timer.seconds(5)

  # Alert thresholds
  @alert_thresholds %{
    # Alert if >30% cycles fail
    cycle_failure_rate: 0.3,
    # Alert if quality drops >2 points
    quality_degradation: -2.0,
    # Alert if avg time increases 2x
    execution_time_increase: 2.0
  }

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Starts the Observer Interface.

  ## Options

  - `:engine_pid` - PID of the AutonomousEngine to observe
  - `:dashboard_enabled` - Enable real-time dashboard (default: true)
  - `:alert_enabled` - Enable alert system (default: true)
  - `:name` - Process name (default: __MODULE__)

  ## Examples

      {:ok, observer} = ObserverInterface.start_link(engine_pid: engine_pid)

      # Start with custom configuration
      {:ok, observer} = ObserverInterface.start_link(
        engine_pid: engine_pid,
        dashboard_enabled: true,
        alert_enabled: true
      )
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  EMERGENCY KILL SWITCH - Immediately stops all autonomous operations.

  This is the primary safety mechanism for human intervention.
  """
  @spec emergency_kill_switch(pid(), String.t()) :: :ok
  def emergency_kill_switch(observer_pid \\ __MODULE__, reason \\ "Manual emergency stop") do
    Logger.critical("EMERGENCY KILL SWITCH ACTIVATED: #{reason}")
    GenServer.call(observer_pid, {:emergency_kill_switch, reason}, 60_000)
  end

  @doc """
  Pauses autonomous evolution cycles temporarily.
  """
  @spec pause_evolution(pid(), String.t()) :: :ok | {:error, term()}
  def pause_evolution(observer_pid \\ __MODULE__, reason \\ "Manual pause") do
    GenServer.call(observer_pid, {:pause_evolution, reason}, 30_000)
  end

  @doc """
  Resumes paused autonomous evolution cycles.
  """
  @spec resume_evolution(pid()) :: :ok | {:error, term()}
  def resume_evolution(observer_pid \\ __MODULE__) do
    GenServer.call(observer_pid, :resume_evolution, 30_000)
  end

  @doc """
  Gets current dashboard view with all monitoring data.
  """
  @spec get_dashboard_view(pid()) :: dashboard_view()
  def get_dashboard_view(observer_pid \\ __MODULE__) do
    GenServer.call(observer_pid, :get_dashboard_view, 5_000)
  end

  @doc """
  Gets complete audit trail of autonomous decisions and human interventions.
  """
  @spec get_complete_audit_trail(pid()) :: [map()]
  def get_complete_audit_trail(observer_pid \\ __MODULE__) do
    GenServer.call(observer_pid, :get_complete_audit_trail, 10_000)
  end

  @doc """
  Manually prioritizes a specific issue for next autonomous cycle.
  """
  @spec prioritize_issue(pid(), integer(), String.t()) :: :ok | {:error, term()}
  def prioritize_issue(observer_pid \\ __MODULE__, issue_id, reason) do
    GenServer.call(observer_pid, {:prioritize_issue, issue_id, reason}, 10_000)
  end

  @doc """
  Updates autonomous engine configuration through observer interface.
  """
  @spec update_engine_config(pid(), map()) :: :ok | {:error, term()}
  def update_engine_config(observer_pid \\ __MODULE__, config_updates) do
    GenServer.call(observer_pid, {:update_engine_config, config_updates}, 10_000)
  end

  @doc """
  Sets alert thresholds for monitoring.
  """
  @spec set_alert_thresholds(pid(), map()) :: :ok
  def set_alert_thresholds(observer_pid \\ __MODULE__, thresholds) do
    GenServer.call(observer_pid, {:set_alert_thresholds, thresholds}, 5_000)
  end

  @doc """
  Displays real-time dashboard in terminal (for CLI usage).
  """
  @spec display_terminal_dashboard(pid()) :: :ok
  def display_terminal_dashboard(observer_pid \\ __MODULE__) do
    dashboard = get_dashboard_view(observer_pid)
    render_terminal_dashboard(dashboard)
  end

  # ============================================================================
  # GENSERVER CALLBACKS
  # ============================================================================

  @impl true
  def init(opts) do
    engine_pid = Keyword.get(opts, :engine_pid)

    if is_nil(engine_pid) do
      {:stop, :missing_engine_pid}
    else
      # Subscribe to engine events
      :ok = AutonomousEngine.subscribe(engine_pid, self())

      state = %{
        engine_pid: engine_pid,
        subscribed: true,
        status_history: [],
        alerts: [],
        dashboard_config: %{
          enabled: Keyword.get(opts, :dashboard_enabled, true),
          update_interval: @dashboard_update_interval
        },
        emergency_contacts: Keyword.get(opts, :emergency_contacts, []),
        alert_thresholds: @alert_thresholds,
        paused_by_observer: false,
        manual_interventions: []
      }

      # Schedule dashboard updates if enabled
      if state.dashboard_config.enabled do
        Process.send_after(self(), :update_dashboard, state.dashboard_config.update_interval)
      end

      Logger.info("Observer Interface started, monitoring engine #{inspect(engine_pid)}")
      {:ok, state}
    end
  end

  @impl true
  def handle_call({:emergency_kill_switch, reason}, _from, state) do
    Logger.critical("Observer activating emergency kill switch: #{reason}")

    # Stop the autonomous engine immediately
    :ok = AutonomousEngine.emergency_stop(state.engine_pid, reason)

    # Record intervention
    intervention = %{
      timestamp: DateTime.utc_now(),
      type: :emergency_kill_switch,
      reason: reason,
      operator: "human_observer"
    }

    new_state = %{state | manual_interventions: [intervention | state.manual_interventions]}

    # Send emergency notifications
    send_emergency_alert("EMERGENCY KILL SWITCH ACTIVATED: #{reason}", state.emergency_contacts)

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:pause_evolution, reason}, _from, state) do
    Logger.warning("Observer pausing evolution: #{reason}")

    case AutonomousEngine.stop_evolution(state.engine_pid) do
      :ok ->
        intervention = %{
          timestamp: DateTime.utc_now(),
          type: :pause_evolution,
          reason: reason,
          operator: "human_observer"
        }

        new_state = %{
          state
          | paused_by_observer: true,
            manual_interventions: [intervention | state.manual_interventions]
        }

        {:reply, :ok, new_state}

      {:error, reason} = error ->
        Logger.error("Failed to pause evolution: #{reason}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:resume_evolution, _from, state) do
    if state.paused_by_observer do
      Logger.info("Observer resuming evolution")

      case AutonomousEngine.start_evolution(state.engine_pid) do
        :ok ->
          intervention = %{
            timestamp: DateTime.utc_now(),
            type: :resume_evolution,
            operator: "human_observer"
          }

          new_state = %{
            state
            | paused_by_observer: false,
              manual_interventions: [intervention | state.manual_interventions]
          }

          {:reply, :ok, new_state}

        {:error, reason} = error ->
          Logger.error("Failed to resume evolution: #{reason}")
          {:reply, error, state}
      end
    else
      {:reply, {:error, :not_paused_by_observer}, state}
    end
  end

  @impl true
  def handle_call(:get_dashboard_view, _from, state) do
    engine_status = AutonomousEngine.get_status(state.engine_pid)
    dashboard = build_dashboard_view(engine_status, state)
    {:reply, dashboard, state}
  end

  @impl true
  def handle_call(:get_complete_audit_trail, _from, state) do
    engine_audit = AutonomousEngine.get_audit_trail(state.engine_pid)

    complete_audit = %{
      autonomous_engine_events: engine_audit,
      human_interventions: state.manual_interventions,
      alerts_generated: state.alerts,
      combined_timeline:
        build_combined_timeline(engine_audit, state.manual_interventions, state.alerts)
    }

    {:reply, complete_audit, state}
  end

  @impl true
  def handle_call({:prioritize_issue, issue_id, reason}, _from, state) do
    Logger.info("Observer prioritizing issue #{issue_id}: #{reason}")

    # This would integrate with the scoring model to boost issue priority
    intervention = %{
      timestamp: DateTime.utc_now(),
      type: :prioritize_issue,
      issue_id: issue_id,
      reason: reason,
      operator: "human_observer"
    }

    new_state = %{state | manual_interventions: [intervention | state.manual_interventions]}

    # TODO: Integrate with IssueScanner to boost priority
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:update_engine_config, config_updates}, _from, state) do
    Logger.info("Observer updating engine config: #{inspect(config_updates)}")

    case AutonomousEngine.update_config(state.engine_pid, config_updates) do
      :ok ->
        intervention = %{
          timestamp: DateTime.utc_now(),
          type: :config_update,
          config_changes: config_updates,
          operator: "human_observer"
        }

        new_state = %{state | manual_interventions: [intervention | state.manual_interventions]}

        {:reply, :ok, new_state}

      {:error, reason} = error ->
        Logger.error("Failed to update engine config: #{reason}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:set_alert_thresholds, thresholds}, _from, state) do
    new_thresholds = Map.merge(state.alert_thresholds, thresholds)
    new_state = %{state | alert_thresholds: new_thresholds}

    Logger.info("Observer updated alert thresholds: #{inspect(thresholds)}")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info({AutonomousEngine, event_type, event_data}, state) do
    # Receive autonomous engine events
    Logger.debug("Observer received engine event: #{event_type}")

    # Update status history
    status_entry = %{
      timestamp: DateTime.utc_now(),
      event_type: event_type,
      event_data: event_data
    }

    new_status_history = [status_entry | state.status_history] |> Enum.take(1000)

    # Check for alert conditions
    new_alerts = check_alert_conditions(status_entry, state)

    new_state = %{state | status_history: new_status_history, alerts: new_alerts}

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:update_dashboard, state) do
    if state.dashboard_config.enabled do
      # Update dashboard display (could trigger UI updates)
      dashboard = build_dashboard_view(AutonomousEngine.get_status(state.engine_pid), state)

      # Log dashboard summary for CLI monitoring
      log_dashboard_summary(dashboard)

      # Schedule next update
      Process.send_after(self(), :update_dashboard, state.dashboard_config.update_interval)
    end

    {:noreply, state}
  end

  # ============================================================================
  # DASHBOARD BUILDING
  # ============================================================================

  defp build_dashboard_view(engine_status, observer_state) do
    recent_activities = Enum.take(observer_state.status_history, 10)
    active_alerts = Enum.filter(observer_state.alerts, &is_alert_active/1)

    %{
      current_status: %{
        engine_status: engine_status.engine_status,
        current_cycle: engine_status.current_cycle,
        current_issue: engine_status.current_issue,
        last_quality_score: engine_status.last_quality_score,
        paused_by_observer: observer_state.paused_by_observer
      },
      cycle_progress: %{
        total_cycles: engine_status.cycle_stats.total_cycles,
        successful_cycles: engine_status.cycle_stats.successful_cycles,
        failed_cycles: engine_status.cycle_stats.failed_cycles,
        success_rate: calculate_success_rate(engine_status.cycle_stats),
        avg_cycle_time: engine_status.cycle_stats.avg_cycle_time_ms
      },
      quality_trends: build_quality_trends(observer_state.status_history),
      recent_activities: recent_activities,
      alerts: active_alerts,
      controls_available: available_controls(engine_status),
      human_interventions: length(observer_state.manual_interventions)
    }
  end

  defp calculate_success_rate(cycle_stats) do
    if cycle_stats.total_cycles > 0 do
      cycle_stats.successful_cycles / cycle_stats.total_cycles
    else
      0.0
    end
  end

  defp build_quality_trends(status_history) do
    status_history
    |> Enum.filter(&Map.has_key?(&1.event_data, :quality_score_after))
    # Last 20 quality measurements
    |> Enum.take(20)
    |> Enum.map(fn entry ->
      %{
        timestamp: entry.timestamp,
        quality_score: entry.event_data.quality_score_after,
        cycle: entry.event_data.cycle || 0
      }
    end)
    # Chronological order
    |> Enum.reverse()
  end

  defp available_controls(engine_status) do
    base_controls = [:emergency_kill_switch, :pause_evolution, :update_config]

    case engine_status.engine_status do
      :running -> base_controls
      :stopped -> [:start_evolution | base_controls]
      :emergency_stopped -> [:manual_reset | base_controls]
      _ -> base_controls
    end
  end

  # ============================================================================
  # ALERT SYSTEM
  # ============================================================================

  defp check_alert_conditions(status_entry, observer_state) do
    existing_alerts = observer_state.alerts
    thresholds = observer_state.alert_thresholds

    new_alerts =
      []
      |> maybe_add_failure_rate_alert(status_entry, observer_state, thresholds)
      |> maybe_add_quality_degradation_alert(status_entry, thresholds)

    # Merge with existing alerts, removing duplicates
    (existing_alerts ++ new_alerts)
    |> Enum.uniq_by(& &1.alert_type)
    # Keep last 50 alerts
    |> Enum.take(50)
  end

  defp maybe_add_failure_rate_alert(alerts, status_entry, observer_state, thresholds) do
    if status_entry.event_type == :cycle_completed and
         status_entry.event_data.status == :failed do
      recent_cycles = get_recent_cycle_results(observer_state.status_history, 10)
      failure_rate = calculate_failure_rate(recent_cycles)

      if failure_rate > thresholds.cycle_failure_rate do
        alert =
          create_alert(:high_failure_rate, %{
            failure_rate: failure_rate,
            threshold: thresholds.cycle_failure_rate
          })

        [alert | alerts]
      else
        alerts
      end
    else
      alerts
    end
  end

  defp maybe_add_quality_degradation_alert(alerts, status_entry, thresholds) do
    if Map.has_key?(status_entry.event_data, :quality_delta) do
      quality_delta = status_entry.event_data.quality_delta

      if quality_delta < -thresholds.quality_degradation do
        alert =
          create_alert(:quality_degradation, %{
            quality_delta: quality_delta,
            threshold: thresholds.quality_degradation
          })

        [alert | alerts]
      else
        alerts
      end
    else
      alerts
    end
  end

  defp create_alert(alert_type, alert_data) do
    %{
      alert_id: generate_alert_id(),
      alert_type: alert_type,
      timestamp: DateTime.utc_now(),
      severity: determine_alert_severity(alert_type),
      message: generate_alert_message(alert_type, alert_data),
      data: alert_data,
      acknowledged: false,
      active: true
    }
  end

  defp determine_alert_severity(:high_failure_rate), do: :warning
  defp determine_alert_severity(:quality_degradation), do: :critical
  defp determine_alert_severity(:execution_time_increase), do: :info
  defp determine_alert_severity(_), do: :info

  defp generate_alert_message(:high_failure_rate, data) do
    "High failure rate detected: #{Float.round(data.failure_rate * 100, 1)}% (threshold: #{Float.round(data.threshold * 100, 1)}%)"
  end

  defp generate_alert_message(:quality_degradation, data) do
    "Quality degradation detected: #{Float.round(data.quality_delta, 1)} points (threshold: #{data.threshold})"
  end

  defp generate_alert_message(alert_type, _data) do
    "Alert: #{alert_type}"
  end

  defp generate_alert_id do
    timestamp = System.system_time(:nanosecond)
    "alert_#{timestamp}"
  end

  defp is_alert_active(alert) do
    alert.active and not alert.acknowledged
  end

  defp get_recent_cycle_results(status_history, count) do
    status_history
    |> Enum.filter(&(&1.event_type == :cycle_completed))
    |> Enum.take(count)
    |> Enum.map(& &1.event_data)
  end

  defp calculate_failure_rate(cycle_results) do
    if Enum.empty?(cycle_results) do
      0.0
    else
      failed_count = Enum.count(cycle_results, &(&1.status in [:failed, :error]))
      failed_count / length(cycle_results)
    end
  end

  # ============================================================================
  # AUDIT TRAIL BUILDING
  # ============================================================================

  defp build_combined_timeline(engine_events, human_interventions, alerts) do
    all_events = []

    # Add engine events
    all_events =
      all_events ++
        Enum.map(engine_events, fn event ->
          %{
            timestamp: event.timestamp,
            source: :autonomous_engine,
            type: event.event_type,
            data: event
          }
        end)

    # Add human interventions
    all_events =
      all_events ++
        Enum.map(human_interventions, fn intervention ->
          %{
            timestamp: intervention.timestamp,
            source: :human_observer,
            type: intervention.type,
            data: intervention
          }
        end)

    # Add alerts
    all_events =
      all_events ++
        Enum.map(alerts, fn alert ->
          %{
            timestamp: alert.timestamp,
            source: :alert_system,
            type: alert.alert_type,
            data: alert
          }
        end)

    # Sort by timestamp (most recent first)
    Enum.sort_by(all_events, & &1.timestamp, {:desc, DateTime})
  end

  # ============================================================================
  # TERMINAL DASHBOARD RENDERING
  # ============================================================================

  defp render_terminal_dashboard(dashboard) do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("🤖 AUTONOMOUS EVOLUTION OBSERVER DASHBOARD")
    IO.puts(String.duplicate("=", 80))

    # Status section
    IO.puts("\n📊 CURRENT STATUS:")
    IO.puts("  Engine Status: #{dashboard.current_status.engine_status}")
    IO.puts("  Current Cycle: #{dashboard.current_status.current_cycle}")
    IO.puts("  Quality Score: #{dashboard.current_status.last_quality_score}")

    if dashboard.current_status.paused_by_observer do
      IO.puts("  ⚠️  PAUSED BY OBSERVER")
    end

    # Progress section
    IO.puts("\n📈 CYCLE PROGRESS:")
    IO.puts("  Total Cycles: #{dashboard.cycle_progress.total_cycles}")
    IO.puts("  Success Rate: #{Float.round(dashboard.cycle_progress.success_rate * 100, 1)}%")
    IO.puts("  Avg Cycle Time: #{format_duration(dashboard.cycle_progress.avg_cycle_time)}")

    # Alerts section
    if not Enum.empty?(dashboard.alerts) do
      IO.puts("\n🚨 ACTIVE ALERTS:")

      for alert <- Enum.take(dashboard.alerts, 5) do
        severity_icon =
          case alert.severity do
            :critical -> "🔴"
            :warning -> "🟠"
            :info -> "🔵"
          end

        IO.puts("  #{severity_icon} #{alert.message}")
      end
    end

    # Recent activities
    if not Enum.empty?(dashboard.recent_activities) do
      IO.puts("\n📝 RECENT ACTIVITIES:")

      for activity <- Enum.take(dashboard.recent_activities, 3) do
        time_str = DateTime.to_time(activity.timestamp) |> Time.to_string() |> String.slice(0, 8)
        IO.puts("  #{time_str} - #{activity.event_type}")
      end
    end

    # Controls
    IO.puts("\n🎛️  AVAILABLE CONTROLS:")
    IO.puts("  [K] Emergency Kill Switch")
    IO.puts("  [P] Pause Evolution")
    IO.puts("  [R] Resume Evolution")
    IO.puts("  [Q] Quit Observer")

    IO.puts(String.duplicate("=", 80))
  end

  defp log_dashboard_summary(dashboard) do
    status = dashboard.current_status.engine_status
    cycle = dashboard.current_status.current_cycle
    quality = dashboard.current_status.last_quality_score
    alerts_count = length(dashboard.alerts)

    Logger.info(
      "Dashboard: Status=#{status}, Cycle=#{cycle}, Quality=#{quality}, Alerts=#{alerts_count}"
    )
  end

  defp format_duration(ms) when is_number(ms) and ms > 0 do
    cond do
      ms < 1000 -> "#{round(ms)}ms"
      ms < 60_000 -> "#{Float.round(ms / 1000, 1)}s"
      ms < 3_600_000 -> "#{Float.round(ms / 60_000, 1)}m"
      true -> "#{Float.round(ms / 3_600_000, 1)}h"
    end
  end

  defp format_duration(_), do: "N/A"

  # ============================================================================
  # EMERGENCY NOTIFICATIONS
  # ============================================================================

  defp send_emergency_alert(message, emergency_contacts) do
    Logger.critical("EMERGENCY ALERT: #{message}")

    # In production, would send actual notifications
    for contact <- emergency_contacts do
      Logger.info("Emergency alert sent to: #{contact}")
      # TODO: Implement actual notification sending (email, Slack, SMS, etc.)
    end

    :ok
  end
end
