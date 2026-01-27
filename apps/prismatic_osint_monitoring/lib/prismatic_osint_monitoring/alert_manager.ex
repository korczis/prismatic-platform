defmodule PrismaticOsintMonitoring.AlertManager do
  @moduledoc """
  Alert management with PagerDuty integration.

  Handles alert routing, deduplication, and delivery to PagerDuty
  for critical OSINT operational issues.

  ## Configuration

  ```elixir
  config :prismatic_osint_monitoring,
    pagerduty_api_key: System.get_env("PAGERDUTY_API_KEY"),
    pagerduty_integration_key: System.get_env("PAGERDUTY_INTEGRATION_KEY"),
    alert_cooldown_seconds: 300
  ```

  ## Alert Severities

  - `:critical` - Production-impacting issues (immediate page)
  - `:error` - Service degradation (alert without page)
  - `:warning` - Potential issues (monitor)
  - `:info` - Informational events (log only)
  """

  use GenServer

  require Logger

  @pagerduty_events_url "https://events.pagerduty.com/v2/enqueue"

  defmodule Alert do
    @moduledoc false
    @type severity :: :critical | :error | :warning | :info

    @type t :: %__MODULE__{
            severity: severity(),
            title: String.t(),
            details: map(),
            timestamp: DateTime.t(),
            fingerprint: String.t()
          }

    defstruct [:severity, :title, :details, :timestamp, :fingerprint]
  end

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec send_alert(Alert.severity(), String.t(), map()) :: :ok | {:error, term()}
  def send_alert(severity, title, details \\ %{}) do
    GenServer.call(__MODULE__, {:send_alert, severity, title, details})
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting AlertManager")

    api_key = Application.get_env(:prismatic_osint_monitoring, :pagerduty_api_key)
    integration_key = Application.get_env(:prismatic_osint_monitoring, :pagerduty_integration_key)
    cooldown = Application.get_env(:prismatic_osint_monitoring, :alert_cooldown_seconds, 300)

    if is_nil(api_key) or is_nil(integration_key) do
      Logger.warning("PagerDuty credentials not configured - alerts will be logged only")
    end

    state = %{
      api_key: api_key,
      integration_key: integration_key,
      cooldown_seconds: cooldown,
      recent_alerts: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:send_alert, severity, title, details}, _from, state) do
    alert = %Alert{
      severity: severity,
      title: title,
      details: details,
      timestamp: DateTime.utc_now(),
      fingerprint: generate_fingerprint(severity, title)
    }

    result =
      if should_send_alert?(alert, state) do
        send_alert_internal(alert, state)
      else
        Logger.debug("Alert suppressed by cooldown", fingerprint: alert.fingerprint)
        {:ok, :suppressed}
      end

    # Update recent alerts tracking
    new_state = update_recent_alerts(alert, state)

    {:reply, result, new_state}
  end

  ## Private Functions

  defp should_send_alert?(alert, state) do
    case Map.get(state.recent_alerts, alert.fingerprint) do
      nil ->
        true

      last_sent ->
        seconds_since = DateTime.diff(alert.timestamp, last_sent, :second)
        seconds_since >= state.cooldown_seconds
    end
  end

  defp send_alert_internal(alert, state) do
    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :osint, :alert, :send, :start],
      %{system_time: System.system_time()},
      %{severity: alert.severity, channel: :pagerduty}
    )

    result =
      if configured?(state) do
        send_to_pagerduty(alert, state)
      else
        log_alert_only(alert)
      end

    # Track alert metrics
    case result do
      {:ok, _} ->
        :telemetry.execute(
          [:prismatic, :osint, :alert, :sent, :count],
          %{count: 1},
          %{severity: alert.severity, channel: :pagerduty}
        )

      {:error, error_type} ->
        :telemetry.execute(
          [:prismatic, :osint, :alert, :failed, :count],
          %{count: 1},
          %{severity: alert.severity, channel: :pagerduty, error_type: error_type}
        )
    end

    result
  end

  defp send_to_pagerduty(alert, state) do
    payload = %{
      routing_key: state.integration_key,
      event_action: "trigger",
      dedup_key: alert.fingerprint,
      payload: %{
        summary: alert.title,
        severity: pagerduty_severity(alert.severity),
        source: "prismatic-osint-monitoring",
        timestamp: DateTime.to_iso8601(alert.timestamp),
        custom_details: alert.details
      }
    }

    Logger.info("Sending alert to PagerDuty",
      severity: alert.severity,
      title: alert.title,
      fingerprint: alert.fingerprint
    )

    case Req.post(@pagerduty_events_url,
           json: payload,
           headers: [{"Authorization", "Token token=#{state.api_key}"}]
         ) do
      {:ok, %{status: status}} when status in 200..299 ->
        Logger.info("Alert sent successfully to PagerDuty")
        {:ok, :sent}

      {:ok, %{status: status, body: body}} ->
        Logger.error("PagerDuty API error",
          status: status,
          body: inspect(body)
        )

        {:error, :api_error}

      {:error, reason} ->
        Logger.error("Failed to send alert to PagerDuty",
          reason: inspect(reason)
        )

        {:error, :network_error}
    end
  end

  defp log_alert_only(alert) do
    log_level =
      case alert.severity do
        :critical -> :error
        :error -> :error
        :warning -> :warning
        :info -> :info
      end

    Logger.log(log_level, "ALERT: #{alert.title}",
      severity: alert.severity,
      details: alert.details,
      timestamp: alert.timestamp
    )

    {:ok, :logged}
  end

  defp configured?(state) do
    not is_nil(state.api_key) and not is_nil(state.integration_key)
  end

  defp pagerduty_severity(:critical), do: "critical"
  defp pagerduty_severity(:error), do: "error"
  defp pagerduty_severity(:warning), do: "warning"
  defp pagerduty_severity(:info), do: "info"

  defp generate_fingerprint(severity, title) do
    :crypto.hash(:sha256, "#{severity}:#{title}")
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  defp update_recent_alerts(alert, state) do
    updated_recent = Map.put(state.recent_alerts, alert.fingerprint, alert.timestamp)

    # Cleanup old entries (older than 2x cooldown)
    cutoff = DateTime.add(alert.timestamp, -state.cooldown_seconds * 2, :second)

    cleaned_recent =
      Enum.filter(updated_recent, fn {_key, timestamp} ->
        DateTime.compare(timestamp, cutoff) == :gt
      end)
      |> Map.new()

    %{state | recent_alerts: cleaned_recent}
  end
end
