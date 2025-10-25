defmodule PrismaticWeb.Alerts.Engine do
  @moduledoc """
  Alert engine for monitoring and triggering alerts based on configurable thresholds.

  This GenServer monitors telemetry events and triggers alerts when thresholds
  are violated. It supports:
  - Configurable alert rules with thresholds
  - Multiple notification channels (webhook, email, PubSub)
  - Alert acknowledgment and resolution
  - Alert history and analytics
  - Rate limiting to prevent alert spam
  """

  use GenServer

  alias PrismaticWeb.Alerts.Alert
  alias PrismaticWeb.Alerts.Rule
  alias PrismaticWeb.PubSub
  alias PrismaticWeb.Telemetry.Observability

  require Logger

  # 5 seconds
  @check_interval 5_000
  # 5 minutes
  @rate_limit_window 300_000
  @max_alerts_per_window 10

  defstruct [
    :alert_rules,
    :active_alerts,
    :alert_history,
    :rate_limits,
    :notification_channels
  ]

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Creates a new alert rule.
  """
  def create_alert_rule(rule_params) do
    GenServer.call(__MODULE__, {:create_alert_rule, rule_params})
  end

  @doc """
  Updates an existing alert rule.
  """
  def update_alert_rule(rule_id, rule_params) do
    GenServer.call(__MODULE__, {:update_alert_rule, rule_id, rule_params})
  end

  @doc """
  Deletes an alert rule.
  """
  def delete_alert_rule(rule_id) do
    GenServer.call(__MODULE__, {:delete_alert_rule, rule_id})
  end

  @doc """
  Gets all alert rules.
  """
  def list_alert_rules do
    GenServer.call(__MODULE__, :list_alert_rules)
  end

  @doc """
  Gets all active alerts.
  """
  def list_active_alerts do
    GenServer.call(__MODULE__, :list_active_alerts)
  end

  @doc """
  Acknowledges an alert.
  """
  def acknowledge_alert(alert_id, user_id) do
    GenServer.call(__MODULE__, {:acknowledge_alert, alert_id, user_id})
  end

  @doc """
  Resolves an alert.
  """
  def resolve_alert(alert_id, user_id, resolution_note \\ nil) do
    GenServer.call(__MODULE__, {:resolve_alert, alert_id, user_id, resolution_note})
  end

  @doc """
  Manually triggers an alert for testing.
  """
  def trigger_test_alert(rule_id, test_value) do
    GenServer.cast(__MODULE__, {:trigger_test_alert, rule_id, test_value})
  end

  ## Server Implementation

  @impl true
  def init(_opts) do
    # Attach telemetry handlers
    attach_telemetry_handlers()

    # Schedule periodic alert checks
    :timer.send_interval(@check_interval, self(), :check_alerts)

    state = %__MODULE__{
      alert_rules: load_default_alert_rules(),
      active_alerts: %{},
      alert_history: [],
      rate_limits: %{},
      notification_channels: load_notification_channels()
    }

    Logger.info("Alert engine started with #{map_size(state.alert_rules)} rules")
    {:ok, state}
  end

  @impl true
  def handle_call({:create_alert_rule, rule_params}, _from, state) do
    case Rule.create(rule_params) do
      {:ok, rule} ->
        updated_rules = Map.put(state.alert_rules, rule.id, rule)
        Logger.info("Created alert rule: #{rule.name} (#{rule.id})")
        {:reply, {:ok, rule}, %{state | alert_rules: updated_rules}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:update_alert_rule, rule_id, rule_params}, _from, state) do
    case Map.get(state.alert_rules, rule_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      existing_rule ->
        case Rule.update(existing_rule, rule_params) do
          {:ok, updated_rule} ->
            updated_rules = Map.put(state.alert_rules, rule_id, updated_rule)
            Logger.info("Updated alert rule: #{updated_rule.name} (#{rule_id})")
            {:reply, {:ok, updated_rule}, %{state | alert_rules: updated_rules}}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call({:delete_alert_rule, rule_id}, _from, state) do
    case Map.pop(state.alert_rules, rule_id) do
      {nil, _} ->
        {:reply, {:error, :not_found}, state}

      {deleted_rule, updated_rules} ->
        Logger.info("Deleted alert rule: #{deleted_rule.name} (#{rule_id})")
        {:reply, {:ok, deleted_rule}, %{state | alert_rules: updated_rules}}
    end
  end

  @impl true
  def handle_call(:list_alert_rules, _from, state) do
    rules = Map.values(state.alert_rules)
    {:reply, rules, state}
  end

  @impl true
  def handle_call(:list_active_alerts, _from, state) do
    alerts = Map.values(state.active_alerts)
    {:reply, alerts, state}
  end

  @impl true
  def handle_call({:acknowledge_alert, alert_id, user_id}, _from, state) do
    case Map.get(state.active_alerts, alert_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      alert ->
        acknowledged_alert = Alert.acknowledge(alert, user_id)
        updated_alerts = Map.put(state.active_alerts, alert_id, acknowledged_alert)

        Observability.emit_alert_acknowledged(alert_id, user_id)

        # Broadcast alert acknowledgment
        PubSub.broadcast("observability_alerts", {:alert_acknowledged, acknowledged_alert})

        Logger.info("Alert acknowledged: #{alert.title} by user #{user_id}")
        {:reply, {:ok, acknowledged_alert}, %{state | active_alerts: updated_alerts}}
    end
  end

  @impl true
  def handle_call({:resolve_alert, alert_id, user_id, resolution_note}, _from, state) do
    case Map.pop(state.active_alerts, alert_id) do
      {nil, _} ->
        {:reply, {:error, :not_found}, state}

      {alert, updated_alerts} ->
        resolved_alert = Alert.resolve(alert, user_id, resolution_note)

        # Add to history
        updated_history = Enum.take([resolved_alert | state.alert_history], 1000)

        # Keep last 1000 alerts

        # Broadcast alert resolution
        PubSub.broadcast("observability_alerts", {:alert_resolved, resolved_alert})

        Logger.info("Alert resolved: #{alert.title} by user #{user_id}")
        {:reply, {:ok, resolved_alert}, %{state | active_alerts: updated_alerts, alert_history: updated_history}}
    end
  end

  @impl true
  def handle_cast({:trigger_test_alert, rule_id, test_value}, state) do
    case Map.get(state.alert_rules, rule_id) do
      nil ->
        Logger.warning("Test alert failed: rule #{rule_id} not found")
        {:noreply, state}

      rule ->
        alert = Alert.create_from_rule(rule, test_value, %{test: true})
        updated_state = trigger_alert(alert, state)
        {:noreply, updated_state}
    end
  end

  @impl true
  def handle_info(:check_alerts, state) do
    # This is handled by telemetry events, but we could add periodic checks here
    {:noreply, state}
  end

  @impl true
  def handle_info({:threshold_violation, metric_name, _threshold, actual_value, metadata}, state) do
    # Find matching alert rules
    matching_rules =
      Enum.filter(state.alert_rules, fn {_id, rule} ->
        rule.metric_name == metric_name and rule.enabled
      end)

    updated_state =
      Enum.reduce(matching_rules, state, fn {_rule_id, rule}, acc_state ->
        if Rule.threshold_violated?(rule, actual_value) do
          # Check rate limiting
          if should_trigger_alert?(rule.id, acc_state.rate_limits) do
            alert = Alert.create_from_rule(rule, actual_value, metadata)
            trigger_alert(alert, acc_state)
          else
            Logger.debug("Alert rate limited: #{rule.name}")
            acc_state
          end
        else
          acc_state
        end
      end)

    {:noreply, updated_state}
  end

  ## Private Functions

  defp attach_telemetry_handlers do
    events = [
      [:observability, :threshold, :violated],
      [:observability, :circuit_breaker, :state_change],
      [:observability, :health, :status_change]
    ]

    :telemetry.attach_many(
      "alert-engine",
      events,
      &handle_telemetry_event/4,
      nil
    )
  end

  defp handle_telemetry_event([:observability, :threshold, :violated], measurements, metadata, _config) do
    send(
      self(),
      {:threshold_violation, metadata.metric_name, measurements.threshold, measurements.actual_value, metadata}
    )
  end

  defp handle_telemetry_event([:observability, :circuit_breaker, :state_change], _measurements, metadata, _config) do
    if metadata.new_state == "open" do
      # Circuit breaker opened - trigger alert
      send(self(), {:threshold_violation, "circuit_breaker_open", 0, 1, metadata})
    end
  end

  defp handle_telemetry_event([:observability, :health, :status_change], _measurements, metadata, _config) do
    if metadata.new_status in ["unhealthy", "critical"] do
      # Health status degraded - trigger alert
      send(self(), {:threshold_violation, "health_status", 0, 1, metadata})
    end
  end

  defp trigger_alert(alert, state) do
    # Add to active alerts
    updated_alerts = Map.put(state.active_alerts, alert.id, alert)

    # Update rate limits
    updated_rate_limits = update_rate_limits(alert.rule_id, state.rate_limits)

    # Send notifications
    send_notifications(alert, state.notification_channels)

    # Emit telemetry event
    Observability.emit_alert_triggered(alert.id, alert.severity)

    # Broadcast to subscribers
    PubSub.broadcast("observability_alerts", {:alert_triggered, alert})

    Logger.warning("Alert triggered: #{alert.title} (#{alert.severity})")

    %{state | active_alerts: updated_alerts, rate_limits: updated_rate_limits}
  end

  defp should_trigger_alert?(rule_id, rate_limits) do
    case Map.get(rate_limits, rule_id) do
      nil ->
        true

      %{count: count, window_start: window_start} ->
        now = DateTime.utc_now()
        window_elapsed = DateTime.diff(now, window_start, :millisecond)

        if window_elapsed > @rate_limit_window do
          # New window
          true
        else
          count < @max_alerts_per_window
        end
    end
  end

  defp update_rate_limits(rule_id, rate_limits) do
    now = DateTime.utc_now()

    case Map.get(rate_limits, rule_id) do
      nil ->
        Map.put(rate_limits, rule_id, %{count: 1, window_start: now})

      %{count: count, window_start: window_start} ->
        window_elapsed = DateTime.diff(now, window_start, :millisecond)

        if window_elapsed > @rate_limit_window do
          # New window
          Map.put(rate_limits, rule_id, %{count: 1, window_start: now})
        else
          # Same window
          Map.put(rate_limits, rule_id, %{count: count + 1, window_start: window_start})
        end
    end
  end

  defp send_notifications(alert, notification_channels) do
    Enum.each(notification_channels, fn channel ->
      case channel.type do
        :webhook ->
          send_webhook_notification(alert, channel)

        :email ->
          send_email_notification(alert, channel)

        :pubsub ->
          PubSub.broadcast(channel.topic, {:alert_notification, alert})

        _ ->
          Logger.warning("Unknown notification channel type: #{channel.type}")
      end
    end)
  end

  defp send_webhook_notification(alert, channel) do
    payload = %{
      alert_id: alert.id,
      title: alert.title,
      description: alert.description,
      severity: alert.severity,
      metric_name: alert.metric_name,
      threshold: alert.threshold,
      actual_value: alert.actual_value,
      triggered_at: alert.triggered_at
    }

    # Use Finch for HTTP requests
    request = Finch.build(:post, channel.url, [{"content-type", "application/json"}], Jason.encode!(payload))

    case Finch.request(request, PrismaticWeb.Finch) do
      {:ok, %{status: status}} when status in 200..299 ->
        Logger.info("Webhook notification sent successfully for alert #{alert.id}")

      {:ok, %{status: status}} ->
        Logger.error("Webhook notification failed for alert #{alert.id}: HTTP #{status}")

      {:error, reason} ->
        Logger.error("Webhook notification failed for alert #{alert.id}: #{inspect(reason)}")
    end
  end

  defp send_email_notification(alert, channel) do
    # TODO(PLAT-328): Implement email notifications using Swoosh [priority:medium, feature]
    Logger.info("Email notification would be sent to #{channel.recipient} for alert #{alert.id}")
  end

  defp load_default_alert_rules do
    %{
      "high_latency" =>
        Rule.new(%{
          id: "high_latency",
          name: "High Latency",
          description: "Average response time is too high",
          metric_name: "average_latency",
          threshold: 2000,
          operator: :gt,
          severity: :warning,
          enabled: true
        }),
      "high_error_rate" =>
        Rule.new(%{
          id: "high_error_rate",
          name: "High Error Rate",
          description: "Error rate is above acceptable threshold",
          metric_name: "error_rate",
          threshold: 5.0,
          operator: :gt,
          severity: :critical,
          enabled: true
        }),
      "low_throughput" =>
        Rule.new(%{
          id: "low_throughput",
          name: "Low Throughput",
          description: "Request throughput is below expected levels",
          metric_name: "throughput",
          threshold: 1.0,
          operator: :lt,
          severity: :warning,
          enabled: true
        }),
      "circuit_breaker_open" =>
        Rule.new(%{
          id: "circuit_breaker_open",
          name: "Circuit Breaker Open",
          description: "A circuit breaker has opened due to failures",
          metric_name: "circuit_breaker_open",
          threshold: 0,
          operator: :gt,
          severity: :critical,
          enabled: true
        })
    }
  end

  defp load_notification_channels do
    [
      %{
        type: :pubsub,
        topic: "observability_alerts"
      }
      # Add webhook and email channels as needed
    ]
  end
end
