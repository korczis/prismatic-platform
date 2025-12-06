defmodule Prismatic.Production.Alerting do
  @moduledoc """
  Production alerting system for critical event notification.

  UNIVERSE ECHO ENHANCEMENT - Production Infrastructure Excellence

  Supports multiple notification channels:
  - Slack webhooks
  - PagerDuty events
  - Email notifications
  - Custom webhook handlers

  ## Usage

      # Send an alert
      Alerting.send_alert(:critical, "Database connection failed",
        details: %{error: "connection refused"},
        component: "database"
      )

      # Configure channels
      Alerting.configure_channel(:slack, %{
        webhook_url: "https://hooks.slack.com/...",
        channel: "#alerts"
      })

  ## Alert Severity Levels

  - `:critical` - Immediate attention required, pages on-call
  - `:warning` - Should be investigated soon
  - `:info` - Informational, logged but not paged

  @vsn "1.0.0"
  """

  use GenServer
  require Logger

  @type severity :: :critical | :warning | :info
  @type channel :: :slack | :pagerduty | :email | :webhook
  @type alert :: %{
          id: String.t(),
          severity: severity(),
          title: String.t(),
          details: map(),
          timestamp: DateTime.t(),
          component: String.t() | nil,
          acknowledged: boolean()
        }

  @type channel_config :: %{
          enabled: boolean(),
          config: map()
        }

  @type state :: %{
          channels: %{channel() => channel_config()},
          alerts: [alert()],
          alert_history: [alert()],
          dedup_window: pos_integer(),
          recent_alerts: %{String.t() => DateTime.t()}
        }

  # Deduplication window in seconds
  @default_dedup_window 300

  # ==========================================================================
  # Client API
  # ==========================================================================

  @doc """
  Starts the alerting service.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Sends an alert through configured channels.
  """
  @spec send_alert(severity(), String.t(), keyword()) :: :ok | {:error, term()}
  def send_alert(severity, title, opts \\ []) do
    GenServer.call(__MODULE__, {:send_alert, severity, title, opts}, 10_000)
  end

  @doc """
  Configures a notification channel.
  """
  @spec configure_channel(channel(), map()) :: :ok
  def configure_channel(channel, config) do
    GenServer.call(__MODULE__, {:configure_channel, channel, config}, 5_000)
  end

  @doc """
  Acknowledges an alert by ID.
  """
  @spec acknowledge_alert(String.t()) :: :ok | {:error, :not_found}
  def acknowledge_alert(alert_id) do
    GenServer.call(__MODULE__, {:acknowledge, alert_id}, 5_000)
  end

  @doc """
  Returns all active (unacknowledged) alerts.
  """
  @spec get_active_alerts() :: [alert()]
  def get_active_alerts do
    GenServer.call(__MODULE__, :get_active_alerts, 5_000)
  end

  @doc """
  Returns alert history.
  """
  @spec get_alert_history(keyword()) :: [alert()]
  def get_alert_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_history, opts}, 5_000)
  end

  @doc """
  Tests alert delivery to all configured channels.
  """
  @spec test_channels() :: %{channel() => :ok | {:error, term()}}
  def test_channels do
    GenServer.call(__MODULE__, :test_channels, 30_000)
  end

  # ==========================================================================
  # GenServer Callbacks
  # ==========================================================================

  @impl GenServer
  def init(opts) do
    state = %{
      channels: %{
        slack: %{enabled: false, config: %{}},
        pagerduty: %{enabled: false, config: %{}},
        email: %{enabled: false, config: %{}},
        webhook: %{enabled: false, config: %{}}
      },
      alerts: [],
      alert_history: [],
      dedup_window: Keyword.get(opts, :dedup_window, @default_dedup_window),
      recent_alerts: %{}
    }

    # Load configuration from environment
    state = load_env_config(state)

    Logger.info("[Alerting] Started with channels: #{inspect(Map.keys(state.channels))}")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:send_alert, severity, title, opts}, _from, state) do
    alert_key = generate_alert_key(severity, title, opts)

    # Check for deduplication
    if should_dedupe?(alert_key, state) do
      Logger.debug("[Alerting] Suppressed duplicate alert: #{title}")
      {:reply, :ok, state}
    else
      alert = create_alert(severity, title, opts)

      # Send to all enabled channels
      results = dispatch_alert(alert, state.channels)

      # Update state
      new_state =
        state
        |> Map.update!(:alerts, &[alert | &1])
        |> Map.update!(:alert_history, &[alert | Enum.take(&1, 999)])
        |> Map.update!(:recent_alerts, &Map.put(&1, alert_key, DateTime.utc_now()))

      Logger.info("[Alerting] Sent #{severity} alert: #{title}")

      case results do
        %{errors: []} -> {:reply, :ok, new_state}
        %{errors: errors} -> {:reply, {:error, errors}, new_state}
      end
    end
  end

  @impl GenServer
  def handle_call({:configure_channel, channel, config}, _from, state) do
    channel_config = %{
      enabled: Map.get(config, :enabled, true),
      config: config
    }

    new_channels = Map.put(state.channels, channel, channel_config)

    Logger.info("[Alerting] Configured channel: #{channel}")
    {:reply, :ok, %{state | channels: new_channels}}
  end

  @impl GenServer
  def handle_call({:acknowledge, alert_id}, _from, state) do
    case Enum.find_index(state.alerts, &(&1.id == alert_id)) do
      nil ->
        {:reply, {:error, :not_found}, state}

      index ->
        {alert, alerts} = List.pop_at(state.alerts, index)
        updated_alert = %{alert | acknowledged: true}
        new_history = [updated_alert | state.alert_history]

        Logger.info("[Alerting] Acknowledged alert: #{alert_id}")
        {:reply, :ok, %{state | alerts: alerts, alert_history: new_history}}
    end
  end

  @impl GenServer
  def handle_call(:get_active_alerts, _from, state) do
    {:reply, state.alerts, state}
  end

  @impl GenServer
  def handle_call({:get_history, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    history = Enum.take(state.alert_history, limit)
    {:reply, history, state}
  end

  @impl GenServer
  def handle_call(:test_channels, _from, state) do
    test_alert = create_alert(:info, "Test alert from Prismatic Platform", [])

    results =
      state.channels
      |> Enum.filter(fn {_channel, config} -> config.enabled end)
      |> Enum.map(fn {channel, config} ->
        result =
          try do
            send_to_channel(channel, config.config, test_alert)
          rescue
            e -> {:error, Exception.message(e)}
          end

        {channel, result}
      end)
      |> Map.new()

    {:reply, results, state}
  end

  # ==========================================================================
  # Private Functions
  # ==========================================================================

  defp load_env_config(state) do
    channels = state.channels

    # Load Slack config from environment
    channels =
      case System.get_env("SLACK_WEBHOOK_URL") do
        nil ->
          channels

        url ->
          Map.put(channels, :slack, %{
            enabled: true,
            config: %{
              webhook_url: url,
              channel: System.get_env("SLACK_ALERT_CHANNEL", "#alerts")
            }
          })
      end

    # Load PagerDuty config
    channels =
      case System.get_env("PAGERDUTY_ROUTING_KEY") do
        nil ->
          channels

        key ->
          Map.put(channels, :pagerduty, %{
            enabled: true,
            config: %{routing_key: key}
          })
      end

    %{state | channels: channels}
  end

  defp create_alert(severity, title, opts) do
    %{
      id: generate_alert_id(),
      severity: severity,
      title: title,
      details: Keyword.get(opts, :details, %{}),
      timestamp: DateTime.utc_now(),
      component: Keyword.get(opts, :component),
      acknowledged: false
    }
  end

  defp generate_alert_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp generate_alert_key(severity, title, opts) do
    component = Keyword.get(opts, :component, "default")
    "#{severity}:#{component}:#{title}"
  end

  defp should_dedupe?(alert_key, state) do
    case Map.get(state.recent_alerts, alert_key) do
      nil ->
        false

      last_time ->
        diff = DateTime.diff(DateTime.utc_now(), last_time)
        diff < state.dedup_window
    end
  end

  defp dispatch_alert(alert, channels) do
    results =
      channels
      |> Enum.filter(fn {_channel, config} -> config.enabled end)
      |> Enum.filter(fn {_channel, config} ->
        # Only send critical alerts to PagerDuty
        case config do
          %{config: %{routing_key: _}} -> alert.severity == :critical
          _ -> true
        end
      end)
      |> Enum.map(fn {channel, config} ->
        Task.async(fn ->
          try do
            result = send_to_channel(channel, config.config, alert)
            {channel, result}
          rescue
            e -> {channel, {:error, Exception.message(e)}}
          end
        end)
      end)
      |> Task.await_many(5_000)

    errors =
      results
      |> Enum.filter(fn {_channel, result} -> match?({:error, _}, result) end)
      |> Enum.map(fn {channel, {:error, reason}} -> {channel, reason} end)

    %{results: results, errors: errors}
  end

  defp send_to_channel(:slack, config, alert) do
    webhook_url = Map.get(config, :webhook_url)

    if is_nil(webhook_url) do
      {:error, :no_webhook_url}
    else
      payload = build_slack_payload(alert, config)
      send_http_post(webhook_url, payload)
    end
  end

  defp send_to_channel(:pagerduty, config, alert) do
    routing_key = Map.get(config, :routing_key)

    if is_nil(routing_key) do
      {:error, :no_routing_key}
    else
      payload = build_pagerduty_payload(alert, routing_key)
      send_http_post("https://events.pagerduty.com/v2/enqueue", payload)
    end
  end

  defp send_to_channel(:webhook, config, alert) do
    url = Map.get(config, :url)

    if is_nil(url) do
      {:error, :no_webhook_url}
    else
      payload = Jason.encode!(alert)
      send_http_post(url, payload)
    end
  end

  defp send_to_channel(:email, config, alert) do
    # Email implementation using Prismatic.Mailer
    to_email = Map.get(config, :to_email)
    from_email = Map.get(config, :from_email, "alerts@prismatic-platform.com")

    if is_nil(to_email) do
      {:error, :no_to_email}
    else
      subject = "[#{String.upcase(to_string(alert.severity))}] #{alert.title}"

      body = """
      Alert Details:
      - Severity: #{alert.severity}
      - Component: #{alert.component || "N/A"}
      - Timestamp: #{DateTime.to_iso8601(alert.timestamp)}

      #{alert.title}

      #{if map_size(alert.details) > 0 do
        "Details:\n" <> build_details_text(alert.details)
      else
        ""
      end}

      ---
      Prismatic Platform Alerting System
      Alert ID: #{alert.id}
      """

      try do
        import Swoosh.Email

        email =
          new()
          |> to(to_email)
          |> from({from_email, "Prismatic Alerts"})
          |> subject(subject)
          |> text_body(body)
          |> header("X-Alert-ID", alert.id)

        case Prismatic.Mailer.deliver(email) do
          {:ok, _} -> :ok
          {:error, reason} -> {:error, "Email delivery failed: #{inspect(reason)}"}
        end
      rescue
        e -> {:error, "Email delivery failed: #{Exception.message(e)}"}
      catch
        _, reason -> {:error, "Email delivery failed: #{inspect(reason)}"}
      end
    end
  end

  defp send_to_channel(channel, _config, _alert) do
    {:error, {:unknown_channel, channel}}
  end

  defp build_slack_payload(alert, config) do
    color =
      case alert.severity do
        :critical -> "#ff0000"
        :warning -> "#ffcc00"
        :info -> "#36a64f"
      end

    emoji =
      case alert.severity do
        :critical -> ":rotating_light:"
        :warning -> ":warning:"
        :info -> ":information_source:"
      end

    channel = Map.get(config, :channel, "#alerts")

    %{
      channel: channel,
      attachments: [
        %{
          color: color,
          title: "#{emoji} #{alert.title}",
          text: build_details_text(alert.details),
          fields: [
            %{title: "Severity", value: to_string(alert.severity), short: true},
            %{title: "Component", value: alert.component || "N/A", short: true}
          ],
          footer: "Prismatic Platform Alerting",
          ts: DateTime.to_unix(alert.timestamp)
        }
      ]
    }
    |> Jason.encode!()
  end

  defp build_pagerduty_payload(alert, routing_key) do
    %{
      routing_key: routing_key,
      event_action: "trigger",
      dedup_key: alert.id,
      payload: %{
        summary: alert.title,
        source: "prismatic-platform",
        severity:
          case alert.severity do
            :critical -> "critical"
            :warning -> "warning"
            :info -> "info"
          end,
        timestamp: DateTime.to_iso8601(alert.timestamp),
        component: alert.component,
        custom_details: alert.details
      }
    }
    |> Jason.encode!()
  end

  defp build_details_text(details) when map_size(details) == 0, do: ""

  defp build_details_text(details) do
    details
    |> Enum.map(fn {k, v} -> "#{k}: #{inspect(v)}" end)
    |> Enum.join("\n")
  end

  defp send_http_post(url, payload) do
    case Finch.build(:post, url, [{"Content-Type", "application/json"}], payload)
         |> Finch.request(Prismatic.Finch, receive_timeout: 5_000) do
      {:ok, %{status: status}} when status in 200..299 ->
        :ok

      {:ok, %{status: status, body: body}} ->
        {:error, "HTTP #{status}: #{body}"}

      {:error, reason} ->
        {:error, inspect(reason)}
    end
  end
end
