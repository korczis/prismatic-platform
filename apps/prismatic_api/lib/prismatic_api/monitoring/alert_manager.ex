defmodule PrismaticApi.Monitoring.AlertManager do
  @moduledoc """
  Configurable alert system for the Prismatic API.

  Monitors metrics and triggers alerts when thresholds are exceeded:
  - Error rate alerts
  - Latency alerts
  - Rate limit alerts
  - System health alerts

  ## Alert Channels

  - `:log` - Log alerts (always enabled)
  - `:slack` - Slack webhook notifications
  - `:email` - Email notifications
  - `:webhook` - Custom webhook
  - `:pubsub` - PubSub broadcast

  ## Configuration

      config :prismatic_api, PrismaticApi.Monitoring.AlertManager,
        enabled: true,
        channels: [:log, :slack],
        slack_webhook_url: "https://hooks.slack.com/...",
        rules: [
          %{name: "high_error_rate", metric: :error_rate, threshold: 5.0, severity: :critical},
          %{name: "slow_response", metric: :p95_latency, threshold: 5000, severity: :warning}
        ]

  ## Usage

      # Trigger a manual alert
      AlertManager.trigger_alert(:critical, "Database connection lost", %{db: "primary"})

      # Register a custom rule
      AlertManager.add_rule(%{
        name: "custom_rule",
        metric: :custom_metric,
        threshold: 100,
        severity: :warning
      })
  """

  use GenServer

  require Logger

  @type severity :: :info | :warning | :critical | :emergency
  @type channel :: :log | :slack | :email | :webhook | :pubsub

  @type alert :: %{
          id: String.t(),
          name: String.t(),
          severity: severity(),
          message: String.t(),
          context: map(),
          triggered_at: DateTime.t(),
          acknowledged_at: DateTime.t() | nil,
          resolved_at: DateTime.t() | nil,
          rule: map() | nil
        }

  @type rule :: %{
          name: String.t(),
          metric: atom(),
          threshold: number(),
          severity: severity(),
          comparison: :gt | :lt | :eq | :gte | :lte,
          cooldown_seconds: non_neg_integer(),
          channels: [channel()]
        }

  # Check interval
  @check_interval :timer.seconds(10)

  # Alert cooldown (prevent alert storms)
  @default_cooldown 300

  # Client API

  @doc """
  Starts the AlertManager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Manually triggers an alert.

  ## Examples

      AlertManager.trigger_alert(:critical, "Database connection failed", %{db: "primary"})
  """
  @spec trigger_alert(severity(), String.t(), map()) :: :ok
  def trigger_alert(severity, message, context \\ %{}) do
    GenServer.cast(__MODULE__, {:trigger_alert, severity, message, context})
  end

  @doc """
  Acknowledges an alert by ID.
  """
  @spec acknowledge_alert(String.t(), String.t()) :: :ok | {:error, :not_found}
  def acknowledge_alert(alert_id, acknowledged_by) do
    GenServer.call(__MODULE__, {:acknowledge_alert, alert_id, acknowledged_by}, 15_000)
  end

  @doc """
  Resolves an alert by ID.
  """
  @spec resolve_alert(String.t(), String.t()) :: :ok | {:error, :not_found}
  def resolve_alert(alert_id, resolved_by) do
    GenServer.call(__MODULE__, {:resolve_alert, alert_id, resolved_by}, 15_000)
  end

  @doc """
  Adds a new alert rule.
  """
  @spec add_rule(rule()) :: :ok
  def add_rule(rule) do
    GenServer.cast(__MODULE__, {:add_rule, rule})
  end

  @doc """
  Removes an alert rule by name.
  """
  @spec remove_rule(String.t()) :: :ok
  def remove_rule(rule_name) do
    GenServer.cast(__MODULE__, {:remove_rule, rule_name})
  end

  @doc """
  Returns all active alerts.
  """
  @spec active_alerts() :: [alert()]
  def active_alerts do
    GenServer.call(__MODULE__, :active_alerts, 15_000)
  end

  @doc """
  Returns alert history.
  """
  @spec alert_history(pos_integer()) :: [alert()]
  def alert_history(limit \\ 100) do
    GenServer.call(__MODULE__, {:alert_history, limit}, 15_000)
  end

  @doc """
  Returns all configured rules.
  """
  @spec get_rules() :: [rule()]
  def get_rules do
    GenServer.call(__MODULE__, :get_rules, 15_000)
  end

  @doc """
  Returns alert statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  # Server callbacks

  @impl true
  def init(opts) do
    config = Keyword.get(opts, :config, %{})

    default_rules = [
      %{
        name: "high_error_rate",
        metric: :error_rate,
        threshold: 5.0,
        severity: :critical,
        comparison: :gt,
        cooldown_seconds: @default_cooldown,
        channels: [:log, :pubsub]
      },
      %{
        name: "very_high_error_rate",
        metric: :error_rate,
        threshold: 10.0,
        severity: :emergency,
        comparison: :gt,
        cooldown_seconds: @default_cooldown,
        channels: [:log, :pubsub]
      },
      %{
        name: "slow_p95_response",
        metric: :p95_latency,
        threshold: 5_000_000,
        severity: :warning,
        comparison: :gt,
        cooldown_seconds: @default_cooldown,
        channels: [:log]
      },
      %{
        name: "slow_p99_response",
        metric: :p99_latency,
        threshold: 10_000_000,
        severity: :critical,
        comparison: :gt,
        cooldown_seconds: @default_cooldown,
        channels: [:log, :pubsub]
      },
      %{
        name: "registry_unhealthy",
        metric: :registry_health,
        threshold: 1,
        severity: :critical,
        comparison: :lt,
        cooldown_seconds: 60,
        channels: [:log, :pubsub]
      }
    ]

    state = %{
      enabled: Map.get(config, :enabled, true),
      channels: Map.get(config, :channels, [:log]),
      rules: Map.get(config, :rules, default_rules),
      active_alerts: %{},
      alert_history: [],
      last_triggered: %{},
      stats: %{
        total_triggered: 0,
        total_acknowledged: 0,
        total_resolved: 0,
        by_severity: %{info: 0, warning: 0, critical: 0, emergency: 0}
      }
    }

    # Schedule periodic checks
    if state.enabled do
      schedule_check()
    end

    {:ok, state}
  end

  @impl true
  def handle_call({:acknowledge_alert, alert_id, acknowledged_by}, _from, state) do
    case Map.get(state.active_alerts, alert_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      alert ->
        updated_alert = %{
          alert
          | acknowledged_at: DateTime.utc_now(),
            context: Map.put(alert.context, :acknowledged_by, acknowledged_by)
        }

        state = %{
          state
          | active_alerts: Map.put(state.active_alerts, alert_id, updated_alert),
            stats: Map.update!(state.stats, :total_acknowledged, &(&1 + 1))
        }

        Logger.info("Alert acknowledged: #{alert_id} by #{acknowledged_by}")
        {:reply, :ok, state}
    end
  end

  @impl true
  def handle_call({:resolve_alert, alert_id, resolved_by}, _from, state) do
    case Map.get(state.active_alerts, alert_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      alert ->
        resolved_alert = %{
          alert
          | resolved_at: DateTime.utc_now(),
            context: Map.put(alert.context, :resolved_by, resolved_by)
        }

        state = %{
          state
          | active_alerts: Map.delete(state.active_alerts, alert_id),
            alert_history: [resolved_alert | state.alert_history] |> Enum.take(1000),
            stats: Map.update!(state.stats, :total_resolved, &(&1 + 1))
        }

        Logger.info("Alert resolved: #{alert_id} by #{resolved_by}")
        {:reply, :ok, state}
    end
  end

  @impl true
  def handle_call(:active_alerts, _from, state) do
    alerts = Map.values(state.active_alerts)
    {:reply, alerts, state}
  end

  @impl true
  def handle_call({:alert_history, limit}, _from, state) do
    history = Enum.take(state.alert_history, limit)
    {:reply, history, state}
  end

  @impl true
  def handle_call(:get_rules, _from, state) do
    {:reply, state.rules, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      state.stats
      |> Map.put(:active_count, map_size(state.active_alerts))
      |> Map.put(:history_count, length(state.alert_history))
      |> Map.put(:rule_count, length(state.rules))

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:trigger_alert, severity, message, context}, state) do
    state = create_alert(nil, severity, message, context, state)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:add_rule, rule}, state) do
    rules = [rule | state.rules]
    {:noreply, %{state | rules: rules}}
  end

  @impl true
  def handle_cast({:remove_rule, rule_name}, state) do
    rules = Enum.reject(state.rules, &(&1.name == rule_name))
    {:noreply, %{state | rules: rules}}
  end

  @impl true
  def handle_info(:check_metrics, state) do
    state =
      if state.enabled do
        check_all_rules(state)
      else
        state
      end

    schedule_check()
    {:noreply, state}
  end

  # Private functions

  defp schedule_check do
    Process.send_after(self(), :check_metrics, @check_interval)
  end

  defp check_all_rules(state) do
    metrics = fetch_current_metrics()

    Enum.reduce(state.rules, state, fn rule, acc_state ->
      check_rule(rule, metrics, acc_state)
    end)
  end

  defp check_rule(rule, metrics, state) do
    metric_value = Map.get(metrics, rule.metric)

    if metric_value && threshold_exceeded?(metric_value, rule.threshold, rule.comparison) do
      if can_trigger?(rule.name, state) do
        message = "#{rule.name}: #{rule.metric} is #{metric_value} (threshold: #{rule.threshold})"
        context = %{metric: rule.metric, value: metric_value, threshold: rule.threshold}
        create_alert(rule, rule.severity, message, context, state)
      else
        state
      end
    else
      # Check if we can auto-resolve
      maybe_auto_resolve(rule.name, state)
    end
  end

  defp threshold_exceeded?(value, threshold, :gt), do: value > threshold
  defp threshold_exceeded?(value, threshold, :lt), do: value < threshold
  defp threshold_exceeded?(value, threshold, :eq), do: value == threshold
  defp threshold_exceeded?(value, threshold, :gte), do: value >= threshold
  defp threshold_exceeded?(value, threshold, :lte), do: value <= threshold

  defp can_trigger?(rule_name, state) do
    case Map.get(state.last_triggered, rule_name) do
      nil ->
        true

      last_time ->
        now = System.os_time(:second)
        rule = Enum.find(state.rules, &(&1.name == rule_name))
        cooldown = if rule, do: rule.cooldown_seconds, else: @default_cooldown
        now - last_time > cooldown
    end
  end

  defp create_alert(rule, severity, message, context, state) do
    alert_id = generate_alert_id()
    now = DateTime.utc_now()

    alert = %{
      id: alert_id,
      name: if(rule, do: rule.name, else: "manual_alert"),
      severity: severity,
      message: message,
      context: context,
      triggered_at: now,
      acknowledged_at: nil,
      resolved_at: nil,
      rule: rule
    }

    # Dispatch to channels
    channels = if rule, do: rule.channels, else: state.channels
    dispatch_alert(alert, channels)

    # Update state
    state
    |> put_in([:active_alerts, alert_id], alert)
    |> put_in([:last_triggered, alert.name], System.os_time(:second))
    |> update_in([:stats, :total_triggered], &(&1 + 1))
    |> update_in([:stats, :by_severity, severity], &((&1 || 0) + 1))
  end

  defp maybe_auto_resolve(rule_name, state) do
    alert_to_resolve =
      state.active_alerts
      |> Map.values()
      |> Enum.find(&(&1.name == rule_name && &1.acknowledged_at == nil))

    if alert_to_resolve do
      resolved_alert = %{
        alert_to_resolve
        | resolved_at: DateTime.utc_now(),
          context: Map.put(alert_to_resolve.context, :auto_resolved, true)
      }

      Logger.info("Alert auto-resolved: #{alert_to_resolve.id}")

      state
      |> put_in([:active_alerts], Map.delete(state.active_alerts, alert_to_resolve.id))
      |> update_in([:alert_history], &[resolved_alert | &1])
      |> update_in([:stats, :total_resolved], &(&1 + 1))
    else
      state
    end
  end

  defp dispatch_alert(alert, channels) do
    Enum.each(channels, fn channel ->
      dispatch_to_channel(alert, channel)
    end)
  end

  defp dispatch_to_channel(alert, :log) do
    log_fn =
      case alert.severity do
        :info -> &Logger.info/1
        :warning -> &Logger.warning/1
        :critical -> &Logger.error/1
        :emergency -> &Logger.error/1
      end

    log_fn.("[ALERT:#{alert.severity}] #{alert.message} (#{alert.id})")
  end

  defp dispatch_to_channel(alert, :pubsub) do
    Phoenix.PubSub.broadcast(
      PrismaticApi.PubSub,
      "alerts",
      {:alert_triggered, alert}
    )
  end

  defp dispatch_to_channel(alert, :slack) do
    # In production, this would send to Slack webhook
    Logger.debug("Slack alert: #{alert.message}")
  end

  defp dispatch_to_channel(alert, :email) do
    # In production, this would send email
    Logger.debug("Email alert: #{alert.message}")
  end

  defp dispatch_to_channel(alert, :webhook) do
    # In production, this would call custom webhook
    Logger.debug("Webhook alert: #{alert.message}")
  end

  defp dispatch_to_channel(_alert, _channel), do: :ok

  defp fetch_current_metrics do
    # Get metrics from DashboardData
    try do
      data = PrismaticApi.Monitoring.DashboardData.get_all()

      %{
        error_rate: get_in(data, [:health, :components, :error_rate]) || 0,
        p95_latency: get_in(data, [:requests, :duration, :p95]) || 0,
        p99_latency: get_in(data, [:requests, :duration, :p99]) || 0,
        registry_health: if(PrismaticApi.Discovery.Registry.health() == :ok, do: 1, else: 0),
        request_rate: get_in(data, [:requests, :rate_per_second]) || 0,
        active_endpoints: PrismaticApi.Discovery.Registry.count()
      }
    rescue
      _ -> %{}
    end
  end

  defp generate_alert_id do
    :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
  end
end
