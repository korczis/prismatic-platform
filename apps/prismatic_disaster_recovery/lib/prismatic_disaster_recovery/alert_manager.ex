# TACH:EXEMPT - GenServer, webhook URL env var + guard clause change only
defmodule PrismaticDisasterRecovery.AlertManager do
  @moduledoc """
  Alert Manager for disaster recovery system notifications.

  Manages alert routing, escalation, notification channels, and alert suppression
  with support for multiple notification backends (email, Slack, PagerDuty, webhook).
  """

  use GenServer
  require Logger

  @type alert_severity :: :info | :warning | :critical | :emergency
  @type alert_channel :: :email | :slack | :pagerduty | :webhook | :sms

  @type alert :: %{
    id: String.t(),
    severity: alert_severity(),
    title: String.t(),
    message: String.t(),
    component: String.t(),
    metadata: map(),
    created_at: DateTime.t(),
    acknowledged_at: DateTime.t() | nil,
    resolved_at: DateTime.t() | nil,
    escalated: boolean(),
    suppress_until: DateTime.t() | nil
  }

  defstruct [
    active_alerts: %{},
    alert_history: [],
    notification_channels: %{},
    escalation_rules: %{},
    suppression_rules: %{},
    alert_stats: %{}
  ]

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec backup_failed(map()) :: :ok
  def backup_failed(operation) do
    GenServer.cast(__MODULE__, {:backup_failed, operation})
  end

  @spec recovery_completed(map()) :: :ok
  def recovery_completed(operation) do
    GenServer.cast(__MODULE__, {:recovery_completed, operation})
  end

  @spec recovery_failed(map()) :: :ok
  def recovery_failed(operation) do
    GenServer.cast(__MODULE__, {:recovery_failed, operation})
  end

  @spec integrity_check_failed(map()) :: :ok
  def integrity_check_failed(result) do
    GenServer.cast(__MODULE__, {:integrity_check_failed, result})
  end

  @spec failover_initiated(String.t(), String.t()) :: :ok
  def failover_initiated(source_region, target_region) do
    GenServer.cast(__MODULE__, {:failover_initiated, source_region, target_region})
  end

  @spec failover_completed(String.t()) :: :ok
  def failover_completed(target_region) do
    GenServer.cast(__MODULE__, {:failover_completed, target_region})
  end

  @spec failover_failed(String.t(), String.t()) :: :ok
  def failover_failed(target_region, reason) do
    GenServer.cast(__MODULE__, {:failover_failed, target_region, reason})
  end

  @spec dr_validation_failed([String.t()]) :: :ok
  def dr_validation_failed(issues) do
    GenServer.cast(__MODULE__, {:dr_validation_failed, issues})
  end

  @spec replication_sync_failed(map(), tuple()) :: :ok
  def replication_sync_failed(sync_operation, result) do
    GenServer.cast(__MODULE__, {:replication_sync_failed, sync_operation, result})
  end

  @spec replication_status_changed(String.t(), atom(), atom()) :: :ok
  def replication_status_changed(pair_id, old_status, new_status) do
    GenServer.cast(__MODULE__, {:replication_status_changed, pair_id, old_status, new_status})
  end

  @spec component_critical(map()) :: :ok
  def component_critical(health_result) do
    GenServer.cast(__MODULE__, {:component_critical, health_result})
  end

  @spec component_degraded(map()) :: :ok
  def component_degraded(health_result) do
    GenServer.cast(__MODULE__, {:component_degraded, health_result})
  end

  @spec high_response_time(map()) :: :ok
  def high_response_time(health_result) do
    GenServer.cast(__MODULE__, {:high_response_time, health_result})
  end

  @spec acknowledge_alert(String.t()) :: :ok | {:error, String.t()}
  def acknowledge_alert(alert_id) do
    GenServer.call(__MODULE__, {:acknowledge_alert, alert_id})
  end

  @spec resolve_alert(String.t()) :: :ok | {:error, String.t()}
  def resolve_alert(alert_id) do
    GenServer.call(__MODULE__, {:resolve_alert, alert_id})
  end

  @spec get_active_alerts() :: [alert()]
  def get_active_alerts do
    GenServer.call(__MODULE__, :get_active_alerts)
  end

  @spec get_alert_statistics() :: map()
  def get_alert_statistics do
    GenServer.call(__MODULE__, :get_alert_statistics)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      notification_channels: setup_notification_channels(),
      escalation_rules: setup_escalation_rules(),
      suppression_rules: setup_suppression_rules()
    }

    # Schedule alert processing
    schedule_alert_processing()

    Logger.info("Alert Manager initialized with #{map_size(state.notification_channels)} notification channels")
    {:ok, state}
  end

  @impl true
  def handle_cast({:backup_failed, operation}, state) do
    alert = create_alert(
      :critical,
      "Backup Failed",
      "Backup operation #{operation.id} for target #{operation.target_id} failed: #{operation.error_message}",
      "backup_orchestrator",
      %{operation_id: operation.id, target_id: operation.target_id}
    )

    new_state = process_alert(alert, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:recovery_completed, operation}, state) do
    alert = create_alert(
      :info,
      "Recovery Completed",
      "Point-in-time recovery #{operation.id} completed successfully. Restored #{operation.restored_objects} objects.",
      "point_in_time_recovery",
      %{operation_id: operation.id, restored_objects: operation.restored_objects}
    )

    new_state = process_alert(alert, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:recovery_failed, operation}, state) do
    alert = create_alert(
      :critical,
      "Recovery Failed",
      "Point-in-time recovery #{operation.id} failed: #{operation.error_message}",
      "point_in_time_recovery",
      %{operation_id: operation.id}
    )

    new_state = process_alert(alert, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:integrity_check_failed, result}, state) do
    alert = create_alert(
      :warning,
      "Integrity Check Failed",
      "Backup integrity check #{result.id} failed with #{length(result.issues)} issues: #{Enum.join(result.issues, ", ")}",
      "integrity_checker",
      %{check_id: result.id, issues: result.issues}
    )

    new_state = process_alert(alert, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:failover_initiated, source_region, target_region}, state) do
    alert = create_alert(
      :emergency,
      "Disaster Recovery Failover Initiated",
      "Emergency failover from #{source_region} to #{target_region} has been initiated due to system failure.",
      "disaster_recovery",
      %{source_region: source_region, target_region: target_region}
    )

    new_state = process_alert(alert, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:failover_completed, target_region}, state) do
    alert = create_alert(
      :info,
      "Failover Completed",
      "Disaster recovery failover to #{target_region} completed successfully. System is now running in #{target_region}.",
      "disaster_recovery",
      %{target_region: target_region}
    )

    new_state = process_alert(alert, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:failover_failed, target_region, reason}, state) do
    alert = create_alert(
      :emergency,
      "Failover Failed",
      "CRITICAL: Disaster recovery failover to #{target_region} failed: #{reason}. System may be unavailable.",
      "disaster_recovery",
      %{target_region: target_region, failure_reason: reason}
    )

    new_state = process_alert(alert, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:dr_validation_failed, issues}, state) do
    alert = create_alert(
      :warning,
      "DR Validation Failed",
      "Disaster recovery readiness validation failed with #{length(issues)} issues: #{Enum.join(issues, ", ")}",
      "disaster_recovery",
      %{validation_issues: issues}
    )

    new_state = process_alert(alert, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:replication_sync_failed, sync_operation, result}, state) do
    {:error, reason} = result

    alert = create_alert(
      :warning,
      "Replication Sync Failed",
      "Replication sync #{sync_operation.id} for pair #{sync_operation.pair_id} failed: #{reason}",
      "replication_coordinator",
      %{sync_id: sync_operation.id, pair_id: sync_operation.pair_id}
    )

    new_state = process_alert(alert, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:replication_status_changed, pair_id, old_status, new_status}, state) do
    severity = case new_status do
      :failed -> :critical
      :conflicted -> :warning
      :lagging -> :warning
      _ -> :info
    end

    alert = create_alert(
      severity,
      "Replication Status Changed",
      "Replication pair #{pair_id} status changed from #{old_status} to #{new_status}",
      "replication_coordinator",
      %{pair_id: pair_id, old_status: old_status, new_status: new_status}
    )

    new_state = process_alert(alert, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:component_critical, health_result}, state) do
    alert = create_alert(
      :critical,
      "Component Critical",
      "Component #{health_result.component} is in critical state: #{Enum.join(health_result.issues, ", ")}",
      health_result.component,
      health_result.metrics
    )

    new_state = process_alert(alert, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:component_degraded, health_result}, state) do
    alert = create_alert(
      :warning,
      "Component Degraded",
      "Component #{health_result.component} performance is degraded: #{Enum.join(health_result.issues, ", ")}",
      health_result.component,
      health_result.metrics
    )

    new_state = process_alert(alert, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:high_response_time, health_result}, state) do
    response_time = health_result.response_time_ms

    alert = create_alert(
      :warning,
      "High Response Time",
      "Component #{health_result.component} has high response time: #{response_time}ms",
      health_result.component,
      %{response_time_ms: response_time}
    )

    new_state = process_alert(alert, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_call({:acknowledge_alert, alert_id}, _from, state) do
    case Map.get(state.active_alerts, alert_id) do
      nil ->
        {:reply, {:error, "Alert not found"}, state}

      alert ->
        acknowledged_alert = %{alert | acknowledged_at: DateTime.utc_now()}
        new_active = Map.put(state.active_alerts, alert_id, acknowledged_alert)
        new_state = %{state | active_alerts: new_active}

        Logger.info("Alert #{alert_id} acknowledged")
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:resolve_alert, alert_id}, _from, state) do
    case Map.get(state.active_alerts, alert_id) do
      nil ->
        {:reply, {:error, "Alert not found"}, state}

      alert ->
        resolved_alert = %{alert | resolved_at: DateTime.utc_now()}

        # Move from active to history
        new_active = Map.delete(state.active_alerts, alert_id)
        new_history = [resolved_alert | Enum.take(state.alert_history, 999)]

        new_state = %{state |
          active_alerts: new_active,
          alert_history: new_history
        }

        Logger.info("Alert #{alert_id} resolved")
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:get_active_alerts, _from, state) do
    alerts = Map.values(state.active_alerts) |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
    {:reply, alerts, state}
  end

  @impl true
  def handle_call(:get_alert_statistics, _from, state) do
    stats = calculate_alert_statistics(state)
    {:reply, stats, state}
  end

  @impl true
  def handle_info(:process_alerts, state) do
    new_state = process_escalations(state)
    new_state = process_suppressions(new_state)
    new_state = update_alert_statistics(new_state)

    schedule_alert_processing()
    {:noreply, new_state}
  end

  ## Private Functions

  defp create_alert(severity, title, message, component, metadata) do
    %{
      id: generate_alert_id(),
      severity: severity,
      title: title,
      message: message,
      component: component,
      metadata: metadata,
      created_at: DateTime.utc_now(),
      acknowledged_at: nil,
      resolved_at: nil,
      escalated: false,
      suppress_until: nil
    }
  end

  defp process_alert(alert, state) do
    # Check if alert should be suppressed
    if should_suppress_alert?(alert, state.suppression_rules) do
      Logger.debug("Alert #{alert.id} suppressed")
      state
    else
      # Send notifications
      send_notifications(alert, state.notification_channels)

      # Add to active alerts
      new_active = Map.put(state.active_alerts, alert.id, alert)
      new_state = %{state | active_alerts: new_active}

      Logger.info("Alert #{alert.id} created: #{alert.title}")
      new_state
    end
  end

  defp should_suppress_alert?(alert, suppression_rules) do
    # Check various suppression rules
    component_rules = suppression_rules[alert.component] || []
    global_rules = suppression_rules[:global] || []

    all_rules = component_rules ++ global_rules

    Enum.any?(all_rules, fn rule ->
      apply_suppression_rule(alert, rule)
    end)
  end

  defp apply_suppression_rule(alert, rule) do
    case rule.type do
      :time_window ->
        # Suppress alerts during maintenance windows
        now = DateTime.utc_now()
        Time.compare(DateTime.to_time(now), rule.start_time) != :lt and
        Time.compare(DateTime.to_time(now), rule.end_time) != :gt

      :frequency ->
        # Suppress if too many similar alerts in time window
        # This would require checking recent alert history
        false

      :severity ->
        # Suppress alerts below certain severity
        severity_level(alert.severity) < severity_level(rule.min_severity)

      _ ->
        false
    end
  end

  defp send_notifications(alert, notification_channels) do
    # Determine which channels to use based on alert severity
    channels_for_severity = get_channels_for_severity(alert.severity, notification_channels)

    Enum.each(channels_for_severity, fn {channel_type, channel_config} ->
      spawn(fn -> send_notification(alert, channel_type, channel_config) end)
    end)
  end

  defp get_channels_for_severity(severity, notification_channels) do
    case severity do
      :emergency ->
        # Use all channels for emergency alerts
        Map.to_list(notification_channels)

      :critical ->
        # Use high-priority channels
        Enum.filter(notification_channels, fn {_type, config} ->
          config.priority in [:high, :critical]
        end)

      :warning ->
        # Use medium-priority channels
        Enum.filter(notification_channels, fn {_type, config} ->
          config.priority in [:medium, :high, :critical]
        end)

      :info ->
        # Use low-priority channels only
        Enum.filter(notification_channels, fn {_type, config} ->
          config.priority == :low
        end)
    end
  end

  defp send_notification(alert, channel_type, channel_config) do
    Logger.debug("Sending #{channel_type} notification for alert #{alert.id}")

    try do
      case channel_type do
        :email -> send_email_notification(alert, channel_config)
        :slack -> send_slack_notification(alert, channel_config)
        :pagerduty -> send_pagerduty_notification(alert, channel_config)
        :webhook -> send_webhook_notification(alert, channel_config)
        :sms -> send_sms_notification(alert, channel_config)
      end

      Logger.info("#{channel_type} notification sent for alert #{alert.id}")

    rescue
      error ->
        Logger.error("Failed to send #{channel_type} notification for alert #{alert.id}: #{inspect(error)}")
    end
  end

  defp send_email_notification(alert, _config) do
    # Simulate email sending
    Logger.info("EMAIL: #{alert.title} - #{alert.message}")
  end

  defp send_slack_notification(alert, _config) do
    # Simulate Slack notification
    emoji = case alert.severity do
      :emergency -> "🚨"
      :critical -> "❗"
      :warning -> "⚠️"
      :info -> "ℹ️"
    end

    Logger.info("SLACK: #{emoji} #{alert.title} - #{alert.message}")
  end

  defp send_pagerduty_notification(alert, _config) do
    # Simulate PagerDuty incident creation
    Logger.info("PAGERDUTY: Incident created - #{alert.title}")
  end

  defp send_webhook_notification(_alert, %{url: url}) when url in [nil, ""] do
    :ok
  end

  defp send_webhook_notification(alert, config) do
    payload = %{
      alert_id: alert.id,
      severity: alert.severity,
      title: alert.title,
      message: alert.message,
      component: alert.component,
      created_at: alert.created_at
    }

    Logger.info("WEBHOOK: POST #{config.url} - #{inspect(payload)}")
  end

  defp send_sms_notification(alert, _config) do
    # Simulate SMS sending
    short_message = String.slice(alert.message, 0, 140)
    Logger.info("SMS: #{alert.title}: #{short_message}")
  end

  defp process_escalations(state) do
    escalation_threshold = :timer.minutes(30)  # Escalate after 30 minutes

    alerts_to_escalate = Enum.filter(state.active_alerts, fn {_id, alert} ->
      not alert.escalated and
      alert.severity in [:critical, :emergency] and
      is_nil(alert.acknowledged_at) and
      DateTime.diff(DateTime.utc_now(), alert.created_at, :second) > escalation_threshold
    end)

    Enum.each(alerts_to_escalate, fn {_alert_id, alert} ->
      escalate_alert(alert)
    end)

    # Mark alerts as escalated
    new_active = Enum.reduce(alerts_to_escalate, state.active_alerts, fn {alert_id, alert}, acc ->
      escalated_alert = %{alert | escalated: true}
      Map.put(acc, alert_id, escalated_alert)
    end)

    %{state | active_alerts: new_active}
  end

  defp escalate_alert(alert) do
    Logger.warning("Escalating unacknowledged alert #{alert.id}: #{alert.title}")

    # Create escalation alert
    escalation_alert = create_alert(
      :emergency,
      "ESCALATION: #{alert.title}",
      "UNACKNOWLEDGED CRITICAL ALERT: #{alert.message}. Original alert created at #{alert.created_at}.",
      alert.component,
      Map.merge(alert.metadata, %{escalated_from: alert.id})
    )

    # Send to escalation channels (typically PagerDuty and SMS)
    escalation_channels = %{
      pagerduty: %{priority: :critical, url: "https://events.pagerduty.com/v2/enqueue"},
      sms: %{priority: :critical, phone_numbers: ["+1234567890"]}
    }

    send_notifications(escalation_alert, escalation_channels)
  end

  defp process_suppressions(state) do
    # Remove expired suppressions
    now = DateTime.utc_now()

    new_active = Enum.reduce(state.active_alerts, %{}, fn {alert_id, alert}, acc ->
      if alert.suppress_until && DateTime.compare(now, alert.suppress_until) == :gt do
        # Suppression expired, reactivate alert
        reactivated_alert = %{alert | suppress_until: nil}
        Map.put(acc, alert_id, reactivated_alert)
      else
        Map.put(acc, alert_id, alert)
      end
    end)

    %{state | active_alerts: new_active}
  end

  defp update_alert_statistics(state) do
    now = DateTime.utc_now()
    one_hour_ago = DateTime.add(now, -3600, :second)
    twenty_four_hours_ago = DateTime.add(now, -86400, :second)

    # Calculate statistics from active alerts and recent history
    recent_alerts = state.alert_history
    |> Enum.filter(fn alert -> DateTime.compare(alert.created_at, twenty_four_hours_ago) == :gt end)

    hourly_alerts = recent_alerts
    |> Enum.filter(fn alert -> DateTime.compare(alert.created_at, one_hour_ago) == :gt end)

    stats = %{
      active_alerts: map_size(state.active_alerts),
      alerts_last_hour: length(hourly_alerts),
      alerts_last_24_hours: length(recent_alerts),
      unacknowledged_critical: count_unacknowledged_critical(state.active_alerts),
      mean_time_to_acknowledge: calculate_mttr(recent_alerts, :acknowledged_at),
      mean_time_to_resolve: calculate_mttr(recent_alerts, :resolved_at),
      alerts_by_severity: group_alerts_by_severity(recent_alerts),
      alerts_by_component: group_alerts_by_component(recent_alerts),
      escalation_rate: calculate_escalation_rate(recent_alerts)
    }

    %{state | alert_stats: stats}
  end

  defp count_unacknowledged_critical(active_alerts) do
    Enum.count(active_alerts, fn {_id, alert} ->
      alert.severity in [:critical, :emergency] and is_nil(alert.acknowledged_at)
    end)
  end

  defp calculate_mttr(alerts, field) do
    resolved_alerts = Enum.filter(alerts, fn alert ->
      not is_nil(alert.resolved_at) and not is_nil(Map.get(alert, field))
    end)

    if length(resolved_alerts) > 0 do
      total_time = Enum.sum(Enum.map(resolved_alerts, fn alert ->
        DateTime.diff(Map.get(alert, field), alert.created_at, :second)
      end))

      Float.round(total_time / length(resolved_alerts) / 60, 2)  # Return in minutes
    else
      0.0
    end
  end

  defp group_alerts_by_severity(alerts) do
    Enum.reduce(alerts, %{info: 0, warning: 0, critical: 0, emergency: 0}, fn alert, acc ->
      Map.update(acc, alert.severity, 1, &(&1 + 1))
    end)
  end

  defp group_alerts_by_component(alerts) do
    Enum.reduce(alerts, %{}, fn alert, acc ->
      Map.update(acc, alert.component, 1, &(&1 + 1))
    end)
  end

  defp calculate_escalation_rate(alerts) do
    total_alerts = length(alerts)

    if total_alerts > 0 do
      escalated_alerts = Enum.count(alerts, & &1.escalated)
      Float.round(escalated_alerts / total_alerts * 100, 2)
    else
      0.0
    end
  end

  defp calculate_alert_statistics(state) do
    active_count = map_size(state.active_alerts)

    severity_breakdown = Enum.reduce(state.active_alerts, %{info: 0, warning: 0, critical: 0, emergency: 0}, fn {_id, alert}, acc ->
      Map.update(acc, alert.severity, 1, &(&1 + 1))
    end)

    %{
      active_alerts: active_count,
      critical_alerts: severity_breakdown.critical + severity_breakdown.emergency,
      alerts_by_severity: severity_breakdown,
      total_alerts_today: length(Enum.filter(state.alert_history, fn alert ->
        DateTime.diff(DateTime.utc_now(), alert.created_at, :hour) < 24
      end))
    }
  end

  defp setup_notification_channels do
    %{
      email: %{
        priority: :low,
        smtp_server: "smtp.example.com",
        recipients: ["ops@example.com", "admin@example.com"]
      },
      slack: %{
        priority: :medium,
        webhook_url: "https://hooks.slack.com/services/...",
        channel: "#alerts"
      },
      pagerduty: %{
        priority: :critical,
        integration_key: "your-pagerduty-key",
        url: "https://events.pagerduty.com/v2/enqueue"
      },
      webhook: %{
        priority: :medium,
        url: System.get_env("DR_WEBHOOK_URL", ""),
        headers: %{"Authorization" => "Bearer #{System.get_env("DR_WEBHOOK_TOKEN", "")}"}
      }
    }
  end

  defp setup_escalation_rules do
    %{
      critical_escalation_minutes: 30,
      emergency_escalation_minutes: 15,
      max_escalation_levels: 3,
      escalation_channels: [:pagerduty, :sms],
      on_call_schedule: %{
        # This would integrate with PagerDuty or similar for on-call schedules
        primary: "ops-team",
        secondary: "engineering-team"
      }
    }
  end

  defp setup_suppression_rules do
    %{
      global: [
        %{
          type: :time_window,
          start_time: ~T[02:00:00],
          end_time: ~T[04:00:00],
          reason: "Maintenance window"
        }
      ],
      backup_orchestrator: [
        %{
          type: :frequency,
          max_alerts_per_hour: 10,
          reason: "Rate limiting backup alerts"
        }
      ],
      integrity_checker: [
        %{
          type: :severity,
          min_severity: :warning,
          reason: "Suppress info-level integrity alerts"
        }
      ]
    }
  end

  defp severity_level(:info), do: 1
  defp severity_level(:warning), do: 2
  defp severity_level(:critical), do: 3
  defp severity_level(:emergency), do: 4

  defp generate_alert_id do
    "alert_" <>
      (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)) <>
      "_" <>
      to_string(System.system_time(:millisecond))
  end

  defp schedule_alert_processing do
    # Process alerts every minute
    Process.send_after(self(), :process_alerts, :timer.minutes(1))
  end
end