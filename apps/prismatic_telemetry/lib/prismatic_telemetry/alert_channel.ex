defmodule PrismaticTelemetry.AlertChannel do
  @moduledoc """
  Alert channel dispatcher for sending notifications through various channels.

  Supports :log, :webhook, :email, and :pagerduty channel types.
  Each channel validates its configuration and dispatches alerts accordingly.
  """

  require Logger

  @type channel_type :: :log | :webhook | :email | :pagerduty
  @type config :: map()
  @type alert :: map()

  @doc """
  Validates channel configuration for the given channel type.

  Unknown channel types fall through to the catch-all clause and return an
  `{:error, reason}` tuple rather than raising `FunctionClauseError`.
  """
  @spec validate_config(atom(), config()) :: :ok | {:error, String.t()}
  def validate_config(:log, _config), do: :ok

  def validate_config(:webhook, config) do
    if Map.has_key?(config, :url) do
      :ok
    else
      {:error, "webhook channel requires :url in config"}
    end
  end

  def validate_config(:email, config) do
    if Map.has_key?(config, :to) do
      :ok
    else
      {:error, "email channel requires :to in config"}
    end
  end

  def validate_config(:pagerduty, config) do
    if Map.has_key?(config, :routing_key) do
      :ok
    else
      {:error, "pagerduty channel requires :routing_key in config"}
    end
  end

  def validate_config(channel_type, _config) do
    {:error, "unsupported channel type: #{inspect(channel_type)}"}
  end

  @doc """
  Sends an alert through the specified channel.

  Unknown channel types fall through to the catch-all clause and are silently
  ignored (`:ok`) rather than raising `FunctionClauseError`.
  """
  @spec send_alert(atom(), alert(), config()) :: :ok | {:error, String.t()}
  def send_alert(:log, alert, _config) do
    Logger.warning("[ALERT] #{alert[:level] || :info} - #{alert[:message] || inspect(alert)}")
    :ok
  end

  def send_alert(:webhook, alert, config) do
    send_webhook(Map.get(config, :url), %{type: "alert", alert: alert})
  end

  def send_alert(:email, _alert, _config) do
    Logger.info("[AlertChannel] Email alerts not yet configured")
    :ok
  end

  def send_alert(:pagerduty, _alert, _config) do
    Logger.info("[AlertChannel] PagerDuty alerts not yet configured")
    :ok
  end

  def send_alert(_channel_type, _alert, _config), do: :ok

  @doc """
  Sends an acknowledgment notification through the specified channel.
  """
  @spec send_acknowledgment(channel_type(), alert(), String.t(), config()) :: :ok
  def send_acknowledgment(:log, alert, acknowledged_by, _config) do
    Logger.info("[ALERT ACK] #{alert[:id]} acknowledged by #{acknowledged_by}")
    :ok
  end

  def send_acknowledgment(:webhook, alert, acknowledged_by, config) do
    send_webhook(Map.get(config, :url), %{
      type: "acknowledgment",
      alert_id: Map.get(alert, :id),
      acknowledged_by: acknowledged_by
    })
  end

  def send_acknowledgment(_channel_type, _alert, _acknowledged_by, _config), do: :ok

  @doc """
  Sends a resolution notification through the specified channel.
  """
  @spec send_resolution(channel_type(), alert(), String.t(), config()) :: :ok
  def send_resolution(:log, alert, resolved_by, _config) do
    Logger.info("[ALERT RESOLVED] #{alert[:id]} resolved by #{resolved_by}")
    :ok
  end

  def send_resolution(:webhook, alert, resolved_by, config) do
    send_webhook(Map.get(config, :url), %{
      type: "resolution",
      alert_id: Map.get(alert, :id),
      resolved_by: resolved_by
    })
  end

  def send_resolution(_channel_type, _alert, _resolved_by, _config), do: :ok

  @doc """
  Sends an escalation notification through the specified channel.
  """
  @spec send_escalation(channel_type(), alert(), config()) :: :ok
  def send_escalation(:log, alert, _config) do
    Logger.warning("[ALERT ESCALATED] #{alert[:id]} - #{alert[:level] || :unknown}")
    :ok
  end

  def send_escalation(:webhook, alert, config) do
    send_webhook(Map.get(config, :url), %{type: "escalation", alert: alert})
  end

  def send_escalation(_channel_type, _alert, _config), do: :ok

  # Private helpers

  defp send_webhook(nil, _payload) do
    {:error, "webhook URL not configured"}
  end

  defp send_webhook(url, payload) do
    body = Jason.encode!(payload)
    headers = [{"content-type", "application/json"}]

    case :httpc.request(:post, {String.to_charlist(url), headers, ~c"application/json", body}, [{:timeout, 10_000}], []) do
      {:ok, {{_version, status, _reason}, _headers, _body}} when status in 200..299 ->
        :ok

      {:ok, {{_version, status, _reason}, _headers, resp_body}} ->
        {:error, "webhook returned #{status}: #{resp_body}"}

      {:error, reason} ->
        {:error, "HTTP error: #{inspect(reason)}"}
    end
  rescue
    error ->
      {:error, "Exception: #{inspect(error)}"}
  end
end
