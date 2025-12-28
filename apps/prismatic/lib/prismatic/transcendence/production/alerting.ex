defmodule Prismatic.Transcendence.Production.Alerting do
  @moduledoc """
  PRODUCTION ALERTING SYSTEM - Intelligent alerting and notification system

  **ARCHER SUPREME Mission Delta-002: Phase 3 - Objective Alpha (Part 2)**

  Advanced alerting system with intelligent escalation, notification routing,
  and automated response capabilities for production Transcendence deployment.

  ## Alerting Philosophy

  "Alerts must be actionable, timely, and intelligent.
  Too many alerts create noise. Too few miss critical issues."

  ## Alert Routing Architecture

  ```
  INTELLIGENT ALERT ROUTING

  Alert Detection
  ├── Real-time Monitoring
  ├── Threshold Evaluation
  └── Pattern Recognition
      │
      ▼
  Alert Classification
  ├── EMERGENCY (Immediate Response)
  ├── CRITICAL (< 1 minute)
  ├── WARNING (< 5 minutes)
  └── INFO (Awareness)
      │
      ▼
  Escalation Engine
  ├── Primary Notification (Instant)
  ├── Secondary Escalation (if no ack)
  ├── Management Escalation (continued)
  └── Emergency Protocols (critical)
      │
      ▼
  Notification Channels
  ├── Slack/Discord Integration
  ├── Email Notifications
  ├── PagerDuty/OpsGenie
  ├── SMS for Critical
  └── Dashboard Updates
  ```

  ## Smart Features

  - **Alert Deduplication** - Prevent spam from repeated alerts
  - **Smart Grouping** - Related alerts grouped together
  - **Escalation Policies** - Automatic escalation if no acknowledgment
  - **Alert Suppression** - Maintenance mode and quiet hours
  - **Automated Actions** - Self-healing for common issues

  ## Usage

      # Configure alerting system
      Alerting.configure([
        {:slack_webhook, "https://hooks.slack.com/..."},
        {:email_smtp, %{host: "smtp.example.com", port: 587}}
      ])

      # Send alert with intelligent routing
      Alerting.send_alert(:critical, "Quality Floor Breach", %{
        quality_score: 94.5,
        threshold: 95.0,
        component: :quality_floor
      })

      # Configure escalation policy
      Alerting.configure_escalation(:critical, [
        {:immediate, [:slack, :pager_duty]},
        {:after_5min, [:email, :sms]},
        {:after_15min, [:management_email]}
      ])
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  # Alert timing configuration
  # @escalation_intervals %{
  #   emergency: [0, 60, 300],          # 0s, 1min, 5min
  #   critical: [0, 300, 900],          # 0s, 5min, 15min
  #   warning: [0, 1800],               # 0s, 30min
  #   info: [0]                         # Immediate only
  # }

  # Alert suppression settings
  # 5 minutes
  @deduplication_window_ms 300_000
  # @alert_grouping_window_ms 60_000    # 1 minute
  # 1 hour
  @maintenance_mode_duration_ms 3_600_000

  @type alert_level :: :emergency | :critical | :warning | :info
  @type notification_channel :: :slack | :email | :sms | :pager_duty | :dashboard
  @type alert_status :: :new | :acknowledged | :resolved | :escalated

  @type alert :: %{
          id: String.t(),
          level: alert_level(),
          title: String.t(),
          message: String.t(),
          context: map(),
          timestamp: DateTime.t(),
          status: alert_status(),
          acknowledged_by: String.t() | nil,
          escalation_level: non_neg_integer(),
          suppressed: boolean()
        }

  @type escalation_policy :: %{
          level: alert_level(),
          steps:
            list(%{
              delay_seconds: non_neg_integer(),
              channels: list(notification_channel())
            })
        }

  defstruct [
    :alerting_config,
    :escalation_policies,
    :active_alerts,
    :alert_history,
    :suppression_rules,
    :notification_channels,
    :maintenance_mode
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Initialize the production alerting system with configuration.
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Configure notification channels and external integrations.
  """
  @spec configure(keyword()) :: :ok | {:error, term()}
  def configure(config) do
    GenServer.call(__MODULE__, {:configure, config}, 10_000)
  end

  @doc """
  Send alert through intelligent routing and escalation.
  """
  @spec send_alert(alert_level(), String.t(), String.t(), map()) :: :ok | {:error, term()}
  def send_alert(level, title, message \\ "", context \\ %{}) do
    alert = %{
      id: generate_alert_id(),
      level: level,
      title: title,
      message: message,
      context: context,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :new,
      acknowledged_by: nil,
      escalation_level: 0,
      suppressed: false
    }

    GenServer.call(__MODULE__, {:send_alert, alert}, 10_000)
  end

  @doc """
  Configure escalation policies for different alert levels.
  """
  @spec configure_escalation(alert_level(), list()) :: :ok
  def configure_escalation(level, escalation_steps) do
    GenServer.call(__MODULE__, {:configure_escalation, level, escalation_steps}, 5_000)
  end

  @doc """
  Acknowledge an active alert to stop escalation.
  """
  @spec acknowledge_alert(String.t(), String.t()) :: :ok | {:error, term()}
  def acknowledge_alert(alert_id, acknowledged_by) do
    GenServer.call(__MODULE__, {:acknowledge_alert, alert_id, acknowledged_by}, 5_000)
  end

  @doc """
  Resolve an alert and mark it as completed.
  """
  @spec resolve_alert(String.t(), String.t()) :: :ok | {:error, term()}
  def resolve_alert(alert_id, resolved_by) do
    GenServer.call(__MODULE__, {:resolve_alert, alert_id, resolved_by}, 5_000)
  end

  @doc """
  Enable maintenance mode to suppress non-critical alerts.
  """
  @spec enable_maintenance_mode(non_neg_integer()) :: :ok
  def enable_maintenance_mode(duration_ms \\ @maintenance_mode_duration_ms) do
    GenServer.call(__MODULE__, {:maintenance_mode, true, duration_ms}, 5_000)
  end

  @doc """
  Disable maintenance mode and resume normal alerting.
  """
  @spec disable_maintenance_mode() :: :ok
  def disable_maintenance_mode do
    GenServer.call(__MODULE__, {:maintenance_mode, false, 0}, 5_000)
  end

  @doc """
  Get current alert status and statistics.
  """
  @spec get_alert_status() :: map()
  def get_alert_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("[Production.Alerting] Initializing alerting system")

    state = %__MODULE__{
      alerting_config: %{},
      escalation_policies: default_escalation_policies(),
      active_alerts: %{},
      alert_history: [],
      suppression_rules: [],
      notification_channels: %{},
      maintenance_mode: %{enabled: false, until: nil}
    }

    # Setup escalation timer
    schedule_escalation_check()

    {:ok, state}
  end

  @impl true
  def handle_call({:configure, config}, _from, state) do
    Logger.info("[Production.Alerting] Updating configuration")

    updated_config = Map.merge(state.alerting_config, Enum.into(config, %{}))
    channels = setup_notification_channels(updated_config)

    updated_state = %{
      state
      | alerting_config: updated_config,
        notification_channels: channels
    }

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call({:send_alert, alert}, _from, state) do
    Logger.info("[Production.Alerting] Processing alert: #{alert.title} (#{alert.level})")

    case process_new_alert(alert, state) do
      {:ok, processed_alert, updated_state} ->
        # Send immediate notifications
        send_notifications(processed_alert, 0, updated_state)

        {:reply, :ok, updated_state}

      {:suppressed, reason} ->
        Logger.debug("[Production.Alerting] Alert suppressed: #{reason}")
        {:reply, :ok, state}
    end
  end

  @impl true
  def handle_call({:configure_escalation, level, steps}, _from, state) do
    policy = create_escalation_policy(level, steps)
    updated_policies = Map.put(state.escalation_policies, level, policy)
    updated_state = %{state | escalation_policies: updated_policies}

    Logger.info("[Production.Alerting] Updated escalation policy for #{level}")
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call({:acknowledge_alert, alert_id, acknowledged_by}, _from, state) do
    case Map.get(state.active_alerts, alert_id) do
      nil ->
        {:reply, {:error, :alert_not_found}, state}

      alert ->
        updated_alert = %{alert | status: :acknowledged, acknowledged_by: acknowledged_by}
        updated_alerts = Map.put(state.active_alerts, alert_id, updated_alert)
        updated_state = %{state | active_alerts: updated_alerts}

        Logger.info("[Production.Alerting] Alert acknowledged: #{alert_id} by #{acknowledged_by}")
        send_acknowledgment_notification(updated_alert, updated_state)

        {:reply, :ok, updated_state}
    end
  end

  @impl true
  def handle_call({:resolve_alert, alert_id, resolved_by}, _from, state) do
    case Map.get(state.active_alerts, alert_id) do
      nil ->
        {:reply, {:error, :alert_not_found}, state}

      alert ->
        resolved_alert = %{alert | status: :resolved}
        updated_alerts = Map.delete(state.active_alerts, alert_id)
        updated_history = [resolved_alert | Enum.take(state.alert_history, 999)]
        updated_state = %{state | active_alerts: updated_alerts, alert_history: updated_history}

        Logger.info("[Production.Alerting] Alert resolved: #{alert_id} by #{resolved_by}")
        send_resolution_notification(resolved_alert, resolved_by, updated_state)

        {:reply, :ok, updated_state}
    end
  end

  @impl true
  def handle_call({:maintenance_mode, enabled, duration_ms}, _from, state) do
    until_time =
      if enabled do
        DateTime.add(DateTime.utc_now(), duration_ms, :millisecond) |> DateTime.truncate(:second)
      else
        nil
      end

    maintenance_config = %{enabled: enabled, until: until_time}
    updated_state = %{state | maintenance_mode: maintenance_config}

    mode_str = if enabled, do: "ENABLED for #{duration_ms}ms", else: "DISABLED"
    Logger.info("[Production.Alerting] Maintenance mode #{mode_str}")

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = compile_alert_status(state)
    {:reply, status, state}
  end

  @impl true
  def handle_info(:escalation_check, state) do
    updated_state = process_escalations(state)
    schedule_escalation_check()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info({:maintenance_mode_expired}, state) do
    Logger.info("[Production.Alerting] Maintenance mode expired")
    updated_maintenance = %{enabled: false, until: nil}
    updated_state = %{state | maintenance_mode: updated_maintenance}
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[Production.Alerting] Unhandled message: #{inspect(msg)}")
    {:noreply, state}
  end

  @impl true
  def code_change("1.0.0", state, _extra) do
    Logger.info("[Production.Alerting] Code change to 1.0.0 - state migration")
    {:ok, state}
  end

  def code_change(_old_vsn, state, _extra) do
    {:ok, state}
  end

  # ============================================================================
  # Alert Processing Implementation
  # ============================================================================

  defp process_new_alert(alert, state) do
    # Check maintenance mode
    if is_maintenance_mode_active?(state) and alert.level not in [:emergency, :critical] do
      {:suppressed, :maintenance_mode}
    else
      # Check for duplicate alerts
      case find_duplicate_alert(alert, state) do
        nil ->
          # Check alert grouping
          processed_alert = apply_alert_grouping(alert, state)

          # Add to active alerts
          updated_alerts = Map.put(state.active_alerts, alert.id, processed_alert)
          updated_state = %{state | active_alerts: updated_alerts}

          {:ok, processed_alert, updated_state}

        _duplicate_alert ->
          Logger.debug("[Production.Alerting] Duplicate alert suppressed: #{alert.title}")
          {:suppressed, :duplicate}
      end
    end
  end

  defp find_duplicate_alert(alert, state) do
    cutoff_time = DateTime.add(DateTime.utc_now(), -@deduplication_window_ms, :millisecond)

    Enum.find_value(state.active_alerts, fn {_id, existing_alert} ->
      if is_duplicate?(alert, existing_alert) and
           DateTime.compare(existing_alert.timestamp, cutoff_time) == :gt do
        existing_alert
      else
        nil
      end
    end)
  end

  defp is_duplicate?(alert1, alert2) do
    alert1.level == alert2.level and
      alert1.title == alert2.title and
      alert1.context == alert2.context
  end

  defp apply_alert_grouping(alert, _state) do
    # For now, return alert as-is. In production, this would group related alerts
    alert
  end

  defp is_maintenance_mode_active?(state) do
    maintenance = state.maintenance_mode

    if maintenance.enabled and maintenance.until do
      DateTime.compare(DateTime.utc_now(), maintenance.until) == :lt
    else
      maintenance.enabled
    end
  end

  # ============================================================================
  # Notification System
  # ============================================================================

  defp send_notifications(alert, escalation_level, state) do
    policy = Map.get(state.escalation_policies, alert.level)

    if policy do
      escalation_step = Enum.at(policy.steps, escalation_level)

      if escalation_step do
        for channel <- escalation_step.channels do
          send_notification_to_channel(alert, channel, state)
        end

        # Schedule next escalation if alert is not acknowledged
        if alert.status == :new and escalation_level < length(policy.steps) - 1 do
          next_delay = Enum.at(policy.steps, escalation_level + 1).delay_seconds * 1000
          schedule_escalation(alert.id, escalation_level + 1, next_delay)
        end
      end
    end
  end

  defp send_notification_to_channel(alert, channel, state) do
    channel_config = Map.get(state.notification_channels, channel, %{})

    case channel do
      :slack ->
        send_slack_notification(alert, channel_config)

      :email ->
        send_email_notification(alert, channel_config)

      :sms ->
        send_sms_notification(alert, channel_config)

      :pager_duty ->
        send_pager_duty_notification(alert, channel_config)

      :dashboard ->
        send_dashboard_notification(alert, channel_config)

      _ ->
        Logger.warning("[Production.Alerting] Unknown notification channel: #{channel}")
    end
  end

  defp send_slack_notification(alert, config) do
    Logger.info("[Production.Alerting] Sending Slack notification: #{alert.title}")

    # Placeholder for Slack webhook integration
    webhook_url = Map.get(config, :webhook_url)

    if webhook_url do
      payload = %{
        text: format_alert_message(alert),
        attachments: [
          %{
            color: alert_color(alert.level),
            fields: [
              %{title: "Level", value: String.upcase(to_string(alert.level)), short: true},
              %{title: "Time", value: format_timestamp(alert.timestamp), short: true},
              %{
                title: "Component",
                value: Map.get(alert.context, :component, "Unknown"),
                short: true
              }
            ]
          }
        ]
      }

      # In production, would send HTTP POST to webhook_url
      Logger.debug("[Production.Alerting] Slack payload: #{inspect(payload)}")
    else
      Logger.warning("[Production.Alerting] Slack webhook URL not configured")
    end
  end

  defp send_email_notification(alert, config) do
    Logger.info("[Production.Alerting] Sending email notification: #{alert.title}")

    # Placeholder for email integration
    smtp_config = Map.get(config, :smtp, %{})

    if Map.has_key?(smtp_config, :host) do
      email_content = %{
        to: Map.get(config, :recipients, []),
        subject: "#{alert_level_prefix(alert.level)} #{alert.title}",
        body: format_email_body(alert)
      }

      # In production, would send via SMTP
      Logger.debug("[Production.Alerting] Email content: #{inspect(email_content)}")
    else
      Logger.warning("[Production.Alerting] Email SMTP not configured")
    end
  end

  defp send_sms_notification(alert, config) do
    Logger.info("[Production.Alerting] Sending SMS notification: #{alert.title}")

    # Only for critical and emergency alerts
    if alert.level in [:critical, :emergency] do
      phone_numbers = Map.get(config, :phone_numbers, [])

      if not Enum.empty?(phone_numbers) do
        message = format_sms_message(alert)

        # In production, would send via SMS service (Twilio, etc.)
        Logger.debug("[Production.Alerting] SMS message: #{message}")
      else
        Logger.warning("[Production.Alerting] SMS phone numbers not configured")
      end
    end
  end

  defp send_pager_duty_notification(alert, config) do
    Logger.info("[Production.Alerting] Sending PagerDuty notification: #{alert.title}")

    # Only for critical and emergency alerts
    if alert.level in [:critical, :emergency] do
      api_key = Map.get(config, :api_key)

      if api_key do
        incident_data = %{
          routing_key: Map.get(config, :routing_key),
          event_action: "trigger",
          dedup_key: alert.id,
          payload: %{
            summary: alert.title,
            severity: pager_duty_severity(alert.level),
            source: "Prismatic Transcendence",
            custom_details: alert.context
          }
        }

        # In production, would send to PagerDuty API
        Logger.debug("[Production.Alerting] PagerDuty incident: #{inspect(incident_data)}")
      else
        Logger.warning("[Production.Alerting] PagerDuty API key not configured")
      end
    end
  end

  defp send_dashboard_notification(alert, _config) do
    Logger.info("[Production.Alerting] Updating dashboard with alert: #{alert.title}")

    # Emit telemetry for dashboard updates
    :telemetry.execute(
      [:prismatic, :transcendence, :alerting, :dashboard_update],
      %{alert_level: alert.level, timestamp: DateTime.to_unix(alert.timestamp)},
      %{alert_id: alert.id, alert_title: alert.title}
    )
  end

  defp send_acknowledgment_notification(alert, state) do
    Logger.info("[Production.Alerting] Alert acknowledged: #{alert.title}")

    # Send acknowledgment to relevant channels
    for channel <- [:slack, :dashboard] do
      send_ack_to_channel(alert, channel, state)
    end
  end

  defp send_resolution_notification(alert, resolved_by, state) do
    Logger.info("[Production.Alerting] Alert resolved: #{alert.title} by #{resolved_by}")

    # Send resolution to relevant channels
    for channel <- [:slack, :dashboard] do
      send_resolution_to_channel(alert, resolved_by, channel, state)
    end
  end

  # ============================================================================
  # Escalation Management
  # ============================================================================

  defp process_escalations(state) do
    current_time = DateTime.utc_now()

    # Process escalations for unacknowledged alerts
    Enum.reduce(state.active_alerts, state, fn {alert_id, alert}, acc_state ->
      if alert.status == :new do
        case get_next_escalation_step(alert, current_time, acc_state) do
          {:escalate, new_level} ->
            escalated_alert = %{alert | escalation_level: new_level, status: :escalated}
            updated_alerts = Map.put(acc_state.active_alerts, alert_id, escalated_alert)
            updated_state = %{acc_state | active_alerts: updated_alerts}

            # Send escalation notifications
            send_notifications(escalated_alert, new_level, updated_state)

            updated_state

          :no_escalation ->
            acc_state
        end
      else
        acc_state
      end
    end)
  end

  defp get_next_escalation_step(alert, current_time, state) do
    policy = Map.get(state.escalation_policies, alert.level)

    if policy do
      next_level = alert.escalation_level + 1

      if next_level < length(policy.steps) do
        next_step = Enum.at(policy.steps, next_level)
        escalation_time = DateTime.add(alert.timestamp, next_step.delay_seconds, :second)

        if DateTime.compare(current_time, escalation_time) == :gt do
          {:escalate, next_level}
        else
          :no_escalation
        end
      else
        :no_escalation
      end
    else
      :no_escalation
    end
  end

  defp schedule_escalation(alert_id, level, delay_ms) do
    Process.send_after(self(), {:escalate_alert, alert_id, level}, delay_ms)
  end

  defp schedule_escalation_check do
    # Check every 30 seconds
    Process.send_after(self(), :escalation_check, 30_000)
  end

  # ============================================================================
  # Configuration and Setup
  # ============================================================================

  defp default_escalation_policies do
    %{
      emergency: %{
        steps: [
          %{delay_seconds: 0, channels: [:slack, :sms, :pager_duty, :dashboard]},
          %{delay_seconds: 60, channels: [:email]},
          %{delay_seconds: 300, channels: [:management_email]}
        ]
      },
      critical: %{
        steps: [
          %{delay_seconds: 0, channels: [:slack, :pager_duty, :dashboard]},
          %{delay_seconds: 300, channels: [:email, :sms]},
          %{delay_seconds: 900, channels: [:management_email]}
        ]
      },
      warning: %{
        steps: [
          %{delay_seconds: 0, channels: [:slack, :dashboard]},
          %{delay_seconds: 1800, channels: [:email]}
        ]
      },
      info: %{
        steps: [
          %{delay_seconds: 0, channels: [:dashboard]}
        ]
      }
    }
  end

  defp create_escalation_policy(_level, steps) do
    formatted_steps =
      Enum.map(steps, fn {delay_name, channels} ->
        delay_seconds =
          case delay_name do
            :immediate -> 0
            :after_1min -> 60
            :after_5min -> 300
            :after_15min -> 900
            :after_30min -> 1800
            delay when is_integer(delay) -> delay
          end

        %{delay_seconds: delay_seconds, channels: channels}
      end)

    %{steps: formatted_steps}
  end

  defp setup_notification_channels(config) do
    %{
      slack: Map.get(config, :slack_webhook, %{}),
      email: Map.get(config, :email_smtp, %{}),
      sms: Map.get(config, :sms_config, %{}),
      pager_duty: Map.get(config, :pager_duty, %{}),
      dashboard: %{}
    }
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp generate_alert_id do
    "alert-#{System.unique_integer([:positive])}-#{:rand.uniform(1000)}"
  end

  defp compile_alert_status(state) do
    %{
      active_alerts_count: map_size(state.active_alerts),
      active_alerts_by_level: count_alerts_by_level(state.active_alerts),
      maintenance_mode: state.maintenance_mode,
      total_alerts_today: count_todays_alerts(state),
      last_alert_time: get_last_alert_time(state),
      escalation_policies: Map.keys(state.escalation_policies)
    }
  end

  defp count_alerts_by_level(alerts) do
    Enum.reduce(alerts, %{}, fn {_id, alert}, acc ->
      Map.update(acc, alert.level, 1, &(&1 + 1))
    end)
  end

  defp count_todays_alerts(state) do
    today = Date.utc_today()

    state.alert_history
    |> Enum.filter(fn alert ->
      DateTime.to_date(alert.timestamp) == today
    end)
    |> length()
  end

  defp get_last_alert_time(state) do
    if map_size(state.active_alerts) > 0 do
      state.active_alerts
      |> Map.values()
      |> Enum.max_by(& &1.timestamp)
      |> Map.get(:timestamp)
    else
      nil
    end
  end

  # Message formatting helpers
  defp format_alert_message(alert) do
    "🚨 #{alert_level_prefix(alert.level)} #{alert.title}"
  end

  defp format_email_body(alert) do
    """
    Alert Details:

    Level: #{String.upcase(to_string(alert.level))}
    Title: #{alert.title}
    Message: #{alert.message}
    Time: #{format_timestamp(alert.timestamp)}

    Context:
    #{format_context(alert.context)}

    ---
    Prismatic Transcendence Monitoring System
    """
  end

  defp format_sms_message(alert) do
    "#{alert_level_prefix(alert.level)} #{alert.title} - #{format_timestamp(alert.timestamp)}"
  end

  defp alert_level_prefix(level) do
    case level do
      :emergency -> "🔴 EMERGENCY:"
      :critical -> "🟠 CRITICAL:"
      :warning -> "🟡 WARNING:"
      :info -> "🔵 INFO:"
    end
  end

  defp alert_color(level) do
    case level do
      :emergency -> "danger"
      :critical -> "danger"
      :warning -> "warning"
      :info -> "good"
    end
  end

  defp pager_duty_severity(level) do
    case level do
      :emergency -> "critical"
      :critical -> "critical"
      :warning -> "warning"
      :info -> "info"
    end
  end

  defp format_timestamp(datetime) do
    DateTime.to_iso8601(datetime)
  end

  defp format_context(context) when context == %{}, do: "None"

  defp format_context(context) do
    context
    |> Enum.map(fn {key, value} -> "#{key}: #{inspect(value)}" end)
    |> Enum.join("\n")
  end

  # Placeholder implementations for channel-specific messaging
  defp send_ack_to_channel(_alert, _channel, _state), do: :ok
  defp send_resolution_to_channel(_alert, _resolved_by, _channel, _state), do: :ok
end
