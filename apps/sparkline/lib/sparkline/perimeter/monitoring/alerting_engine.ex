defmodule Sparkline.Perimeter.Monitoring.AlertingEngine do
  @moduledoc """
  Alerting engine for perimeter monitoring.

  Handles alert generation, analysis, and delivery for
  monitoring changes detected in the perimeter.
  """

  require Logger

  @doc """
  Analyze changes and generate alerts based on thresholds.
  """
  @spec analyze_changes(list(map()), map()) :: list(map())
  def analyze_changes(changes, _monitor_config) do
    changes
    |> Enum.filter(&alert_worthy?/1)
    |> Enum.map(&build_alert/1)
  end

  @doc """
  Process a single alert through the notification pipeline.
  """
  @spec process_alert(map(), map()) :: :ok | {:error, term()}
  def process_alert(alert, _monitor_config) do
    Logger.info("Processing alert: #{alert.id} - #{alert.message}")
    :ok
  end

  @doc """
  Process critical alerts with priority handling.
  """
  @spec process_critical_alert(map(), map()) :: :ok | {:error, term()}
  def process_critical_alert(alert, _monitor_config) do
    Logger.warning("Processing CRITICAL alert: #{alert.id} - #{alert.message}")
    :ok
  end

  @doc """
  Send webhook notification with retry logic.
  """
  @spec send_webhook_with_retry(String.t(), map(), non_neg_integer()) ::
          {:ok, term()} | {:error, term()}
  def send_webhook_with_retry(url, payload, max_retries) do
    do_send_webhook(url, payload, 0, max_retries)
  end

  @doc """
  Send webhook notification.
  """
  @spec send_webhook(String.t(), map()) :: {:ok, term()} | {:error, term()}
  def send_webhook(url, payload) do
    send_webhook_with_retry(url, payload, 1)
  end

  # Private functions

  defp alert_worthy?(change) do
    Map.get(change, :severity) in [:critical, :high, :medium]
  end

  defp build_alert(change) do
    %{
      id: "alert_#{:erlang.unique_integer([:positive])}",
      type: Map.get(change, :type, :change_detected),
      severity: Map.get(change, :severity, :medium),
      message: Map.get(change, :description, "Change detected"),
      details: change,
      timestamp: DateTime.utc_now()
    }
  end

  defp do_send_webhook(_url, _payload, attempts, max_retries) when attempts >= max_retries do
    {:error, :max_retries_exceeded}
  end

  defp do_send_webhook(url, payload, attempts, max_retries) do
    Logger.debug("Sending webhook to #{url} (attempt #{attempts + 1}/#{max_retries})")

    # In production, this would use HTTP client
    # For now, simulate success
    case :rand.uniform(10) do
      n when n > 2 ->
        {:ok, :delivered}

      _ ->
        # Non-blocking backoff using receive/after
        backoff_ms = 100 * (attempts + 1)

        receive do
        after
          backoff_ms -> :ok
        end

        do_send_webhook(url, payload, attempts + 1, max_retries)
    end
  end
end
