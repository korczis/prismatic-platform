defmodule PrismaticSecurity.AlertManager do
  @moduledoc """
  Alert management system for security violations and incidents.

  Handles alerting, notification routing, escalation, and alert lifecycle
  management for the Prismatic Security continuous monitoring system.
  """

  use GenServer
  require Logger

  @type alert_level :: :critical | :high | :medium | :low
  @type alert_status :: :open | :acknowledged | :resolved | :suppressed

  @type alert :: %{
          id: String.t(),
          level: alert_level(),
          status: alert_status(),
          title: String.t(),
          description: String.t(),
          context: map(),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          resolved_at: DateTime.t() | nil,
          escalation_count: non_neg_integer(),
          suppressed_until: DateTime.t() | nil
        }

  @type alert_channel :: %{
          name: String.t(),
          type: :email | :slack | :webhook | :sms,
          config: map(),
          levels: [alert_level()],
          enabled: boolean()
        }

  # Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def send_alert(level, title, description, context \\ %{}) do
    GenServer.cast(__MODULE__, {:send_alert, level, title, description, context})
  end

  def get_status(pid \\ __MODULE__) do
    GenServer.call(pid, :get_status)
  end

  def list_alerts(opts \\ []) do
    GenServer.call(__MODULE__, {:list_alerts, opts})
  end

  def acknowledge_alert(alert_id, user_id \\ "system") do
    GenServer.cast(__MODULE__, {:acknowledge_alert, alert_id, user_id})
  end

  def resolve_alert(alert_id, user_id \\ "system") do
    GenServer.cast(__MODULE__, {:resolve_alert, alert_id, user_id})
  end

  def suppress_alert(alert_id, duration_minutes, reason \\ "Temporary suppression") do
    GenServer.cast(__MODULE__, {:suppress_alert, alert_id, duration_minutes, reason})
  end

  def add_channel(channel_config) do
    GenServer.call(__MODULE__, {:add_channel, channel_config})
  end

  # Server Implementation

  @impl GenServer
  def init(_opts) do
    Logger.info("Starting Prismatic Security Alert Manager")

    state = %{
      alerts: %{},
      channels: load_default_channels(),
      stats: %{
        total_alerts: 0,
        critical_alerts: 0,
        resolved_alerts: 0
      }
    }

    # Schedule periodic cleanup
    schedule_cleanup()

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:send_alert, level, title, description, context}, state) do
    alert = create_alert(level, title, description, context)
    new_alerts = Map.put(state.alerts, alert.id, alert)

    # Update statistics
    new_stats = update_stats(state.stats, level, :created)

    new_state = %{state | alerts: new_alerts, stats: new_stats}

    # Send notifications
    send_notifications(alert, state.channels)

    # Log alert
    log_level = case level do
      :critical -> :error
      :high -> :warning
      :medium -> :info
      :low -> :debug
    end

    Logger.log(log_level, "Security Alert [#{String.upcase(to_string(level))}]: #{title}")

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:acknowledge_alert, alert_id, user_id}, state) do
    case Map.get(state.alerts, alert_id) do
      nil ->
        Logger.warning("Attempted to acknowledge non-existent alert: #{alert_id}")
        {:noreply, state}

      alert ->
        updated_alert = %{alert |
          status: :acknowledged,
          updated_at: DateTime.utc_now()
        }

        new_alerts = Map.put(state.alerts, alert_id, updated_alert)
        new_state = %{state | alerts: new_alerts}

        Logger.info("Alert acknowledged by #{user_id}: #{alert_id}")
        {:noreply, new_state}
    end
  end

  @impl GenServer
  def handle_cast({:resolve_alert, alert_id, user_id}, state) do
    case Map.get(state.alerts, alert_id) do
      nil ->
        Logger.warning("Attempted to resolve non-existent alert: #{alert_id}")
        {:noreply, state}

      alert ->
        updated_alert = %{alert |
          status: :resolved,
          updated_at: DateTime.utc_now(),
          resolved_at: DateTime.utc_now()
        }

        new_alerts = Map.put(state.alerts, alert_id, updated_alert)
        new_stats = update_stats(state.stats, alert.level, :resolved)
        new_state = %{state | alerts: new_alerts, stats: new_stats}

        Logger.info("Alert resolved by #{user_id}: #{alert_id}")
        {:noreply, new_state}
    end
  end

  @impl GenServer
  def handle_cast({:suppress_alert, alert_id, duration_minutes, reason}, state) do
    case Map.get(state.alerts, alert_id) do
      nil ->
        Logger.warning("Attempted to suppress non-existent alert: #{alert_id}")
        {:noreply, state}

      alert ->
        suppress_until = DateTime.add(DateTime.utc_now(), duration_minutes * 60, :second)

        updated_alert = %{alert |
          status: :suppressed,
          updated_at: DateTime.utc_now(),
          suppressed_until: suppress_until
        }

        new_alerts = Map.put(state.alerts, alert_id, updated_alert)
        new_state = %{state | alerts: new_alerts}

        Logger.info("Alert suppressed until #{suppress_until}: #{alert_id} (#{reason})")
        {:noreply, new_state}
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      total_alerts: map_size(state.alerts),
      open_alerts: count_alerts_by_status(state.alerts, :open),
      critical_open: count_critical_open_alerts(state.alerts),
      channels: length(Map.values(state.channels)),
      stats: state.stats
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_call({:list_alerts, opts}, _from, state) do
    alerts = Map.values(state.alerts)

    # Apply filters
    filtered_alerts = apply_alert_filters(alerts, opts)

    # Apply sorting
    _sorted_alerts = sort_alerts(filtered_alerts, Keyword.get(opts, :sort_by, :created_at))

    # Apply pagination
    limit = Keyword.get(opts, :limit, 50)
    offset = Keyword.get(opts, :offset, 0)

    paginated_alerts = alerts
                      |> Enum.drop(offset)
                      |> Enum.take(limit)

    {:reply, paginated_alerts, state}
  end

  @impl GenServer
  def handle_call({:add_channel, channel_config}, _from, state) do
    case validate_channel_config(channel_config) do
      :ok ->
        channel_name = channel_config.name
        new_channels = Map.put(state.channels, channel_name, channel_config)
        new_state = %{state | channels: new_channels}

        Logger.info("Added alert channel: #{channel_name}")
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_info(:cleanup, state) do
    # Clean up old resolved alerts (older than 30 days)
    cutoff_date = DateTime.add(DateTime.utc_now(), -30 * 24 * 60 * 60, :second)

    cleaned_alerts = Enum.filter(state.alerts, fn {_id, alert} ->
      not (alert.status == :resolved and DateTime.compare(alert.resolved_at || cutoff_date, cutoff_date) == :lt)
    end) |> Map.new()

    removed_count = map_size(state.alerts) - map_size(cleaned_alerts)

    if removed_count > 0 do
      Logger.info("Cleaned up #{removed_count} old resolved alerts")
    end

    # Unsuppress alerts whose suppression period has expired
    unsuppressed_alerts = Enum.map(cleaned_alerts, fn {id, alert} ->
      if alert.status == :suppressed and
         alert.suppressed_until &&
         DateTime.compare(DateTime.utc_now(), alert.suppressed_until) == :gt do
        updated_alert = %{alert |
          status: :open,
          suppressed_until: nil,
          updated_at: DateTime.utc_now()
        }
        Logger.info("Alert suppression expired, reopening: #{id}")
        {id, updated_alert}
      else
        {id, alert}
      end
    end) |> Map.new()

    new_state = %{state | alerts: unsuppressed_alerts}

    # Schedule next cleanup
    schedule_cleanup()

    {:noreply, new_state}
  end

  # Private Helper Functions

  defp create_alert(level, title, description, context) do
    alert_id = generate_alert_id()

    %{
      id: alert_id,
      level: level,
      status: :open,
      title: title,
      description: description,
      context: context,
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now(),
      resolved_at: nil,
      escalation_count: 0,
      suppressed_until: nil
    }
  end

  defp generate_alert_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :rand.uniform(999)
    "alert_#{timestamp}_#{random}"
  end

  defp send_notifications(alert, channels) do
    eligible_channels = Enum.filter(channels, fn {_name, channel} ->
      channel.enabled and alert.level in channel.levels
    end)

    Enum.each(eligible_channels, fn {_name, channel} ->
      Task.start(fn ->
        send_channel_notification(channel, alert)
      end)
    end)
  end

  defp send_channel_notification(channel, alert) do
    case channel.type do
      :email ->
        send_email_notification(channel, alert)

      :slack ->
        send_slack_notification(channel, alert)

      :webhook ->
        send_webhook_notification(channel, alert)

      :sms ->
        send_sms_notification(channel, alert)

      _ ->
        Logger.warning("Unknown notification channel type: #{channel.type}")
    end
  rescue
    error ->
      Logger.error("Failed to send notification via #{channel.name}: #{inspect(error)}")
  end

  defp send_email_notification(_channel, alert) do
    # Email notification implementation would go here
    Logger.info("Would send email notification for alert: #{alert.id}")
  end

  defp send_slack_notification(_channel, alert) do
    # Slack notification implementation would go here
    Logger.info("Would send Slack notification for alert: #{alert.id}")
  end

  defp send_webhook_notification(_channel, alert) do
    # Webhook notification implementation would go here
    Logger.info("Would send webhook notification for alert: #{alert.id}")
  end

  defp send_sms_notification(_channel, alert) do
    # SMS notification implementation would go here
    Logger.info("Would send SMS notification for alert: #{alert.id}")
  end

  defp load_default_channels do
    %{
      "console" => %{
        name: "console",
        type: :console,
        config: %{},
        levels: [:critical, :high, :medium, :low],
        enabled: true
      },
      "security_team_email" => %{
        name: "security_team_email",
        type: :email,
        config: %{
          to: "security@example.com",
          subject_prefix: "[PRISMATIC SECURITY]"
        },
        levels: [:critical, :high],
        enabled: false  # Disabled by default, enable with real config
      }
    }
  end

  defp validate_channel_config(config) do
    required_fields = [:name, :type, :levels, :enabled]

    missing_fields = Enum.filter(required_fields, fn field ->
      not Map.has_key?(config, field)
    end)

    case missing_fields do
      [] ->
        if config.type in [:email, :slack, :webhook, :sms, :console] do
          :ok
        else
          {:error, "Invalid channel type: #{config.type}"}
        end

      fields ->
        {:error, "Missing required fields: #{Enum.join(fields, ", ")}"}
    end
  end

  defp update_stats(stats, level, action) do
    case action do
      :created ->
        new_total = stats.total_alerts + 1
        new_critical = if level == :critical, do: stats.critical_alerts + 1, else: stats.critical_alerts
        %{stats | total_alerts: new_total, critical_alerts: new_critical}

      :resolved ->
        new_resolved = stats.resolved_alerts + 1
        %{stats | resolved_alerts: new_resolved}

      _ ->
        stats
    end
  end

  defp count_alerts_by_status(alerts, status) do
    Enum.count(alerts, fn {_id, alert} -> alert.status == status end)
  end

  defp count_critical_open_alerts(alerts) do
    Enum.count(alerts, fn {_id, alert} ->
      alert.level == :critical and alert.status == :open
    end)
  end

  defp apply_alert_filters(alerts, opts) do
    alerts
    |> filter_by_level(Keyword.get(opts, :level))
    |> filter_by_status(Keyword.get(opts, :status))
    |> filter_by_date_range(Keyword.get(opts, :from), Keyword.get(opts, :to))
  end

  defp filter_by_level(alerts, nil), do: alerts
  defp filter_by_level(alerts, level), do: Enum.filter(alerts, &(&1.level == level))

  defp filter_by_status(alerts, nil), do: alerts
  defp filter_by_status(alerts, status), do: Enum.filter(alerts, &(&1.status == status))

  defp filter_by_date_range(alerts, nil, nil), do: alerts
  defp filter_by_date_range(alerts, from, to) do
    Enum.filter(alerts, fn alert ->
      created_at = alert.created_at

      from_ok = is_nil(from) or DateTime.compare(created_at, from) != :lt
      to_ok = is_nil(to) or DateTime.compare(created_at, to) != :gt

      from_ok and to_ok
    end)
  end

  defp sort_alerts(alerts, :created_at) do
    Enum.sort_by(alerts, & &1.created_at, {:desc, DateTime})
  end

  defp sort_alerts(alerts, :level) do
    level_order = %{critical: 0, high: 1, medium: 2, low: 3}
    Enum.sort_by(alerts, &Map.get(level_order, &1.level, 999))
  end

  defp sort_alerts(alerts, :status) do
    status_order = %{open: 0, acknowledged: 1, suppressed: 2, resolved: 3}
    Enum.sort_by(alerts, &Map.get(status_order, &1.status, 999))
  end

  defp sort_alerts(alerts, _), do: alerts

  defp schedule_cleanup do
    # Run cleanup every hour
    Process.send_after(self(), :cleanup, 60 * 60 * 1000)
  end
end