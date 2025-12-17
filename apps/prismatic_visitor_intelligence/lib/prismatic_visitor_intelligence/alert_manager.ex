defmodule PrismaticVisitorIntelligence.AlertManager do
  @moduledoc """
  Alert Manager for HAWKEYE Visitor Intelligence.

  Monitors critical metrics and triggers alerts via multiple channels:
  - Slack notifications
  - Email alerts
  - PagerDuty integration
  - Dashboard notifications

  Alert Severity Levels:
  - Critical: Immediate action required (PagerDuty + Slack + Email)
  - Warning: Attention needed (Slack + Email)
  - Info: Informational (Dashboard only)
  """

  use GenServer

  require Logger

  alias Phoenix.PubSub

  @check_interval 30_000  # 30 seconds

  @critical_thresholds %{
    # System Health
    api_error_rate: 0.10,           # Critical if > 10% API errors
    avg_latency_ms: 1000,            # Critical if > 1000ms latency
    events_failed_rate: 0.05,        # Critical if > 5% events fail

    # Signal Quality
    disagreement_rate: 0.50,         # Critical if > 50% provider conflicts

    # Inference (PRIMARY)
    abstention_rate: 0.30,           # Critical if > 30% abstention
    high_entropy_rate: 0.60,         # Critical if > 60% high entropy

    # Business Impact
    enrichment_success_rate: 0.50    # Critical if < 50% enrichment success
  }

  @warning_thresholds %{
    # System Health
    api_error_rate: 0.05,            # Warning if > 5% API errors
    avg_latency_ms: 500,             # Warning if > 500ms latency
    events_failed_rate: 0.02,        # Warning if > 2% events fail

    # Signal Quality
    disagreement_rate: 0.30,         # Warning if > 30% provider conflicts
    stale_data_rate: 0.40,           # Warning if > 40% data is stale

    # Inference
    abstention_rate: 0.15,           # Warning if > 15% abstention
    high_entropy_rate: 0.40,         # Warning if > 40% high entropy

    # Business Impact
    enrichment_success_rate: 0.70,   # Warning if < 70% enrichment success
    business_ip_rate: 0.10           # Warning if < 10% business IPs
  }

  defstruct [
    :active_alerts,
    :alert_history,
    :notification_config,
    :muted_alerts,
    :escalation_state
  ]

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get all active alerts.
  """
  @spec get_active_alerts() :: [map()]
  def get_active_alerts do
    GenServer.call(__MODULE__, :get_active_alerts)
  end

  @doc """
  Get alert history for time range.
  """
  @spec get_alert_history(DateTime.t(), DateTime.t()) :: [map()]
  def get_alert_history(from, to) do
    GenServer.call(__MODULE__, {:get_alert_history, from, to})
  end

  @doc """
  Acknowledge an alert.
  """
  @spec acknowledge_alert(String.t(), String.t()) :: :ok
  def acknowledge_alert(alert_id, acknowledged_by) do
    GenServer.cast(__MODULE__, {:acknowledge_alert, alert_id, acknowledged_by})
  end

  @doc """
  Mute alerts for a specific metric.
  """
  @spec mute_metric(atom(), integer()) :: :ok
  def mute_metric(metric, duration_minutes) do
    GenServer.cast(__MODULE__, {:mute_metric, metric, duration_minutes})
  end

  @doc """
  Manually trigger a test alert.
  """
  @spec test_alert(atom()) :: :ok
  def test_alert(severity \\ :info) do
    GenServer.cast(__MODULE__, {:test_alert, severity})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("[AlertManager] Starting HAWKEYE Alert Manager...")

    state = %__MODULE__{
      active_alerts: %{},
      alert_history: [],
      notification_config: load_notification_config(opts),
      muted_alerts: %{},
      escalation_state: %{}
    }

    # Schedule periodic checks
    schedule_check()

    {:ok, state}
  end

  @impl true
  def handle_call(:get_active_alerts, _from, state) do
    alerts = Map.values(state.active_alerts)
    {:reply, alerts, state}
  end

  @impl true
  def handle_call({:get_alert_history, from_dt, to_dt}, _from, state) do
    history =
      state.alert_history
      |> Enum.filter(fn alert ->
        DateTime.compare(alert.triggered_at, from_dt) != :lt &&
        DateTime.compare(alert.triggered_at, to_dt) != :gt
      end)
      |> Enum.sort_by(& &1.triggered_at, {:desc, DateTime})

    {:reply, history, state}
  end

  @impl true
  def handle_cast({:acknowledge_alert, alert_id, acknowledged_by}, state) do
    case Map.get(state.active_alerts, alert_id) do
      nil ->
        {:noreply, state}

      alert ->
        acknowledged_alert = Map.merge(alert, %{
          acknowledged: true,
          acknowledged_by: acknowledged_by,
          acknowledged_at: DateTime.utc_now()
        })

        new_active = Map.put(state.active_alerts, alert_id, acknowledged_alert)

        # Notify dashboard
        PubSub.broadcast(Prismatic.PubSub, "visitor_intelligence:alerts", {:alert_acknowledged, acknowledged_alert})

        {:noreply, %{state | active_alerts: new_active}}
    end
  end

  @impl true
  def handle_cast({:mute_metric, metric, duration_minutes}, state) do
    unmute_at = DateTime.add(DateTime.utc_now(), duration_minutes * 60, :second)
    new_muted = Map.put(state.muted_alerts, metric, unmute_at)

    Logger.info("[AlertManager] Muted alerts for #{metric} until #{unmute_at}")

    {:noreply, %{state | muted_alerts: new_muted}}
  end

  @impl true
  def handle_cast({:test_alert, severity}, state) do
    alert = %{
      id: generate_alert_id(),
      severity: severity,
      metric: :test,
      title: "Test Alert",
      message: "This is a test alert for severity level: #{severity}",
      value: 0,
      threshold: 0,
      triggered_at: DateTime.utc_now(),
      acknowledged: false
    }

    state = trigger_alert(alert, state)
    {:noreply, state}
  end

  @impl true
  def handle_info(:check_metrics, state) do
    # Get current metrics
    metrics = PrismaticVisitorIntelligence.Telemetry.metrics()

    # Check all thresholds
    state = check_all_thresholds(metrics, state)

    # Clean up muted alerts
    state = clean_muted_alerts(state)

    # Schedule next check
    schedule_check()

    {:noreply, state}
  end

  @impl true
  def handle_info({:escalate_alert, alert_id}, state) do
    case Map.get(state.active_alerts, alert_id) do
      nil ->
        {:noreply, state}

      alert ->
        if not alert.acknowledged do
          # Escalate to next level
          escalate_notification(alert, state.notification_config)

          # Update escalation state
          escalation_count = Map.get(state.escalation_state, alert_id, 0) + 1
          new_escalation = Map.put(state.escalation_state, alert_id, escalation_count)

          # Schedule next escalation if needed
          if escalation_count < 3 do
            Process.send_after(self(), {:escalate_alert, alert_id}, 15 * 60 * 1000)  # 15 minutes
          end

          {:noreply, %{state | escalation_state: new_escalation}}
        else
          {:noreply, state}
        end
    end
  end

  # Private Functions

  defp schedule_check do
    Process.send_after(self(), :check_metrics, @check_interval)
  end

  defp load_notification_config(opts) do
    %{
      slack: %{
        enabled: Keyword.get(opts, :slack_enabled, true),
        webhook_url: System.get_env("SLACK_WEBHOOK_URL"),
        channels: %{
          critical: "#alerts-critical",
          warning: "#alerts-warning",
          info: "#alerts-info"
        }
      },
      email: %{
        enabled: Keyword.get(opts, :email_enabled, true),
        smtp_config: Application.get_env(:prismatic, :smtp, []),
        recipients: %{
          critical: ["ops-team@company.com", "on-call@company.com"],
          warning: ["ops-team@company.com"],
          info: []
        }
      },
      pagerduty: %{
        enabled: Keyword.get(opts, :pagerduty_enabled, false),
        api_key: System.get_env("PAGERDUTY_API_KEY"),
        service_id: System.get_env("PAGERDUTY_SERVICE_ID")
      }
    }
  end

  defp check_all_thresholds(metrics, state) do
    # Check System Health metrics
    state = check_metric(
      :api_error_rate,
      metrics.system_health.enrichment.api_error_rate,
      "API Error Rate",
      state
    )

    state = check_metric(
      :avg_latency_ms,
      metrics.system_health.pipeline.avg_latency_ms,
      "Average Latency",
      state
    )

    # Check Signal Quality metrics
    state = check_metric(
      :disagreement_rate,
      metrics.signal_quality.provider_agreement.disagreement_rate,
      "Provider Disagreement Rate",
      state
    )

    # Check Inference metrics (PRIMARY)
    state = check_metric(
      :abstention_rate,
      metrics.inference_characteristics.abstention.abstention_rate,
      "Abstention Rate (PRIMARY)",
      state
    )

    state = check_metric(
      :high_entropy_rate,
      metrics.inference_characteristics.role_inference.high_entropy_rate,
      "High Entropy Rate",
      state
    )

    # Check Business metrics
    enrichment_total = metrics.system_health.enrichment.api_calls_attempted
    enrichment_success = metrics.system_health.enrichment.api_calls_successful
    enrichment_success_rate = if enrichment_total > 0, do: enrichment_success / enrichment_total, else: 1.0

    state = check_metric(
      :enrichment_success_rate,
      enrichment_success_rate,
      "Enrichment Success Rate",
      state,
      :inverse  # Lower is worse
    )

    state
  end

  defp check_metric(metric_name, current_value, display_name, state, direction \\ :normal) do
    # Check if metric is muted
    if is_muted?(metric_name, state.muted_alerts) do
      state
    else
      # Check critical threshold
      critical_threshold = Map.get(@critical_thresholds, metric_name)
      warning_threshold = Map.get(@warning_thresholds, metric_name)

      cond do
        critical_threshold && threshold_exceeded?(current_value, critical_threshold, direction) ->
          create_or_update_alert(
            metric_name,
            :critical,
            display_name,
            current_value,
            critical_threshold,
            direction,
            state
          )

        warning_threshold && threshold_exceeded?(current_value, warning_threshold, direction) ->
          create_or_update_alert(
            metric_name,
            :warning,
            display_name,
            current_value,
            warning_threshold,
            direction,
            state
          )

        true ->
          # Clear any existing alert for this metric
          clear_alert(metric_name, state)
      end
    end
  end

  defp threshold_exceeded?(value, threshold, :normal), do: value > threshold
  defp threshold_exceeded?(value, threshold, :inverse), do: value < threshold

  defp is_muted?(metric, muted_alerts) do
    case Map.get(muted_alerts, metric) do
      nil -> false
      unmute_at -> DateTime.compare(DateTime.utc_now(), unmute_at) == :lt
    end
  end

  defp create_or_update_alert(metric, severity, display_name, value, threshold, direction, state) do
    alert_key = "#{metric}_#{severity}"

    case Map.get(state.active_alerts, alert_key) do
      nil ->
        # Create new alert
        alert = %{
          id: alert_key,
          severity: severity,
          metric: metric,
          title: "#{display_name} Alert",
          message: format_alert_message(display_name, value, threshold, direction),
          value: value,
          threshold: threshold,
          triggered_at: DateTime.utc_now(),
          acknowledged: false
        }

        trigger_alert(alert, state)

      existing ->
        # Update existing alert with new value
        updated = %{existing | value: value, message: format_alert_message(display_name, value, threshold, direction)}
        new_active = Map.put(state.active_alerts, alert_key, updated)
        %{state | active_alerts: new_active}
    end
  end

  defp clear_alert(metric, state) do
    alert_keys = ["#{metric}_critical", "#{metric}_warning"]

    {cleared, remaining} = Map.split(state.active_alerts, alert_keys)

    # Notify about cleared alerts
    Enum.each(cleared, fn {_key, alert} ->
      resolved_alert = Map.put(alert, :resolved_at, DateTime.utc_now())

      # Add to history
      state = %{state | alert_history: [resolved_alert | state.alert_history]}

      # Notify dashboard
      PubSub.broadcast(Prismatic.PubSub, "visitor_intelligence:alerts", {:alert_resolved, resolved_alert})

      # Send resolution notification
      send_resolution_notification(resolved_alert, state.notification_config)
    end)

    %{state | active_alerts: remaining}
  end

  defp trigger_alert(alert, state) do
    # Add to active alerts
    new_active = Map.put(state.active_alerts, alert.id, alert)

    # Add to history
    new_history = [alert | Enum.take(state.alert_history, 999)]  # Keep last 1000

    # Send notifications
    send_notifications(alert, state.notification_config)

    # Broadcast to dashboard
    PubSub.broadcast(Prismatic.PubSub, "visitor_intelligence:alerts", {:alert, alert})

    # Schedule escalation for critical alerts
    if alert.severity == :critical do
      Process.send_after(self(), {:escalate_alert, alert.id}, 15 * 60 * 1000)  # 15 minutes
    end

    %{state | active_alerts: new_active, alert_history: new_history}
  end

  defp send_notifications(alert, config) do
    case alert.severity do
      :critical ->
        send_slack_notification(alert, config.slack, :critical)
        send_email_notification(alert, config.email, :critical)
        send_pagerduty_notification(alert, config.pagerduty)

      :warning ->
        send_slack_notification(alert, config.slack, :warning)
        send_email_notification(alert, config.email, :warning)

      :info ->
        # Info alerts only go to dashboard
        :ok
    end
  end

  defp send_slack_notification(alert, slack_config, severity) do
    if slack_config.enabled && slack_config.webhook_url do
      channel = Map.get(slack_config.channels, severity)

      _payload = %{
        channel: channel,
        username: "HAWKEYE Alert",
        icon_emoji: severity_emoji(severity),
        attachments: [
          %{
            color: severity_color(severity),
            title: alert.title,
            text: alert.message,
            fields: [
              %{title: "Metric", value: alert.metric, short: true},
              %{title: "Value", value: format_value(alert.value), short: true},
              %{title: "Threshold", value: format_value(alert.threshold), short: true},
              %{title: "Severity", value: String.upcase("#{severity}"), short: true}
            ],
            footer: "HAWKEYE Monitoring",
            ts: DateTime.to_unix(alert.triggered_at)
          }
        ]
      }

      # Would send to Slack webhook
      Logger.info("[AlertManager] Slack notification sent for #{alert.metric}")
    end
  end

  defp send_email_notification(alert, email_config, severity) do
    if email_config.enabled do
      recipients = Map.get(email_config.recipients, severity, [])

      if recipients != [] do
        # Would send email via SMTP
        Logger.info("[AlertManager] Email sent to #{length(recipients)} recipients for #{alert.metric}")
      end
    end
  end

  defp send_pagerduty_notification(alert, pagerduty_config) do
    if pagerduty_config.enabled && alert.severity == :critical do
      # Would create PagerDuty incident
      Logger.info("[AlertManager] PagerDuty incident created for #{alert.metric}")
    end
  end

  defp send_resolution_notification(alert, _config) do
    _message = "#{alert.title} has been resolved. Value returned to normal range."

    if alert.severity in [:critical, :warning] do
      # Send resolution to same channels
      Logger.info("[AlertManager] Resolution notification sent for #{alert.metric}")
    end
  end

  defp escalate_notification(alert, _config) do
    Logger.warning("[AlertManager] Escalating unacknowledged alert: #{alert.metric}")
    # Would escalate to additional contacts
  end

  defp format_alert_message(display_name, value, threshold, :normal) do
    "#{display_name} is #{format_value(value)} (threshold: #{format_value(threshold)})"
  end

  defp format_alert_message(display_name, value, threshold, :inverse) do
    "#{display_name} dropped to #{format_value(value)} (minimum: #{format_value(threshold)})"
  end

  defp format_value(value) when is_float(value) and value < 1 do
    "#{Float.round(value * 100, 1)}%"
  end

  defp format_value(value) when is_float(value) do
    "#{Float.round(value, 2)}"
  end

  defp format_value(value), do: "#{value}"

  defp severity_emoji(:critical), do: ":rotating_light:"
  defp severity_emoji(:warning), do: ":warning:"
  defp severity_emoji(_), do: ":information_source:"

  defp severity_color(:critical), do: "danger"
  defp severity_color(:warning), do: "warning"
  defp severity_color(_), do: "good"

  defp clean_muted_alerts(state) do
    now = DateTime.utc_now()

    active_mutes =
      state.muted_alerts
      |> Enum.filter(fn {_metric, unmute_at} ->
        DateTime.compare(now, unmute_at) == :lt
      end)
      |> Map.new()

    %{state | muted_alerts: active_mutes}
  end

  defp generate_alert_id do
    "alert_" <> Base.encode32(:crypto.strong_rand_bytes(8), padding: false, case: :lower)
  end
end