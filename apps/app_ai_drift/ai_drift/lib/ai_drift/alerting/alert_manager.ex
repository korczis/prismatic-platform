defmodule AppAiDrift.Alerting.AlertManager do
  @moduledoc """
  Manages alerts for drift detection system
  """

  alias AppAiDrift.Storage.AlertStore
  alias AppAiDrift.Alerting.Alert
  alias AppAiDrift.Integrations.WebhookNotifier

  @doc """
  Create a new alert configuration
  """
  @spec create_alert(map()) :: {:ok, Alert.t()} | {:error, term()}
  def create_alert(params) do
    with {:ok, validated_params} <- validate_alert_params(params),
         alert_data <- build_alert(validated_params),
         {:ok, stored_alert} <- AlertStore.create(alert_data) do
      {:ok, stored_alert}
    else
      {:error, %Ecto.Changeset{} = changeset} ->
        {:error, changeset}

      error ->
        error
    end
  end

  @doc """
  List alerts with optional filters
  """
  @spec list_alerts(map()) :: {:ok, [Alert.t()]} | {:error, term()}
  def list_alerts(filters \\ %{}) do
    AlertStore.list(filters)
  end

  @doc """
  Get a specific alert by ID
  """
  @spec get_alert(String.t(), String.t()) :: {:ok, Alert.t()} | {:error, :not_found}
  def get_alert(alert_id, tenant_id) do
    AlertStore.get(alert_id, tenant_id)
  end

  @doc """
  Update alert status or configuration
  """
  @spec update_alert(String.t(), String.t(), map()) :: {:ok, Alert.t()} | {:error, term()}
  def update_alert(alert_id, tenant_id, updates) do
    with {:ok, alert} <- get_alert(alert_id, tenant_id),
         {:ok, updated_alert} <- apply_updates(alert, updates),
         {:ok, stored} <- AlertStore.update(updated_alert) do
      # Handle status transitions
      handle_status_change(alert, stored)
      {:ok, stored}
    end
  end

  @doc """
  Delete an alert
  """
  @spec delete_alert(String.t(), String.t()) :: :ok | {:error, term()}
  def delete_alert(alert_id, tenant_id) do
    AlertStore.delete(alert_id, tenant_id)
  end

  @doc """
  Trigger an alert based on detected drift
  """
  @spec trigger_alert(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def trigger_alert(alert_id, detection_data) do
    with {:ok, alert} <- AlertStore.get(alert_id, detection_data.tenant_id),
         :ok <- validate_threshold(alert, detection_data),
         {:ok, notification} <- send_notification(alert, detection_data),
         {:ok, _} <- update_alert_status(alert, "triggered") do
      {:ok, notification}
    else
      {:threshold_not_met, _} -> {:ok, %{skipped: true, reason: "threshold_not_met"}}
      error -> error
    end
  end

  @doc """
  Batch check alerts for a system
  """
  @spec check_alerts(String.t(), String.t(), map()) :: {:ok, [map()]} | {:error, term()}
  def check_alerts(system_id, tenant_id, detection_results) do
    with {:ok, alerts} <- list_active_alerts(system_id, tenant_id),
         results <- Enum.map(alerts, &evaluate_alert(&1, detection_results)) do
      {:ok, results}
    end
  end

  # Private functions

  defp validate_alert_params(params) do
    required_fields = ["system_id", "tenant_id", "alert_type", "severity"]

    if Enum.all?(required_fields, &Map.has_key?(params, &1)) do
      {:ok, params}
    else
      {:error, :missing_required_fields}
    end
  end

  defp build_alert(params) do
    %{
      id: Ecto.UUID.generate(),
      system_id: params["system_id"],
      tenant_id: params["tenant_id"],
      alert_type: params["alert_type"],
      severity: params["severity"],
      name: params["name"] || "Alert for #{params["system_id"]}",
      description: params["description"],
      threshold: params["threshold"] || default_threshold(params["alert_type"]),
      conditions: params["conditions"] || %{},
      webhook_url: params["webhook_url"],
      email_recipients: params["email_recipients"] || [],
      slack_channel: params["slack_channel"],
      enabled: Map.get(params, "enabled", true),
      status: "active",
      metadata: params["metadata"] || %{}
    }
  end

  defp default_threshold(alert_type) do
    case alert_type do
      "drift_detected" -> %{"confidence" => 0.8}
      "anomaly_detected" -> %{"score" => 0.7}
      "model_degradation" -> %{"accuracy_drop" => 0.1}
      _ -> %{}
    end
  end

  defp apply_updates(alert, updates) do
    allowed_fields = [
      "status",
      "enabled",
      "threshold",
      "conditions",
      "webhook_url",
      "email_recipients",
      "slack_channel",
      "name",
      "description",
      "severity"
    ]

    updated_alert =
      Enum.reduce(updates, alert, fn {key, value}, acc ->
        if key in allowed_fields do
          Map.put(acc, String.to_existing_atom(key), value)
        else
          acc
        end
      end)
      |> Map.put(:updated_at, DateTime.utc_now())

    {:ok, updated_alert}
  end

  defp handle_status_change(old_alert, new_alert) do
    cond do
      old_alert.status != "acknowledged" and new_alert.status == "acknowledged" ->
        # Log acknowledgement
        :ok

      old_alert.status != "resolved" and new_alert.status == "resolved" ->
        # Log resolution
        :ok

      true ->
        :ok
    end
  end

  defp validate_threshold(%Alert{threshold: threshold}, detection_data) do
    meets_threshold =
      Enum.all?(threshold, fn {metric, expected_value} ->
        actual_value = get_in(detection_data, [String.to_existing_atom(metric)])
        compare_values(actual_value, expected_value, metric)
      end)

    if meets_threshold do
      :ok
    else
      {:threshold_not_met, threshold}
    end
  end

  defp compare_values(nil, _expected, _metric), do: false

  defp compare_values(actual, expected, metric) when metric in ["confidence", "score"] do
    actual >= expected
  end

  defp compare_values(actual, expected, "accuracy_drop") do
    actual >= expected
  end

  defp compare_values(actual, expected, _metric) do
    actual == expected
  end

  defp send_notification(alert, detection_data) do
    notification_data = %{
      alert_id: alert.id,
      alert_type: alert.alert_type,
      severity: alert.severity,
      system_id: alert.system_id,
      tenant_id: alert.tenant_id,
      message: format_alert_message(alert, detection_data),
      detection_data: detection_data,
      timestamp: DateTime.utc_now()
    }

    results = []

    # Send webhook notification
    webhook_result =
      if alert.webhook_url do
        # WebhookNotifier currently always returns {:ok, _} in the mock implementation
        # In production, this would handle errors properly
        case WebhookNotifier.send_notification(alert.webhook_url, notification_data) do
          {:ok, _} ->
            {:webhook, :sent}
            # This clause is for future production implementation when HTTP errors are possible
            # {:error, reason} -> {:webhook, {:failed, reason}}
        end
      end

    results = if webhook_result, do: [webhook_result | results], else: results

    # Broadcast alert via PubSub for real-time dashboard updates
    broadcast_alert_event(notification_data)

    # Here you could add email and Slack notifications
    # For now, we'll just return the webhook result

    {:ok, %{notifications_sent: results, data: notification_data}}
  end

  defp format_alert_message(alert, detection_data) do
    """
    Alert: #{alert.name}
    Type: #{alert.alert_type}
    Severity: #{alert.severity}
    System: #{alert.system_id}

    Detection Details:
    #{format_detection_details(detection_data)}
    """
  end

  defp format_detection_details(detection_data) do
    detection_data
    |> Enum.map(fn {k, v} -> "  - #{k}: #{inspect(v)}" end)
    |> Enum.join("\n")
  end

  defp update_alert_status(alert, status) do
    update_alert(alert.id, alert.tenant_id, %{"status" => status})
  end

  defp list_active_alerts(system_id, tenant_id) do
    list_alerts(%{
      system_id: system_id,
      tenant_id: tenant_id,
      enabled: true,
      status: "active"
    })
  end

  defp evaluate_alert(alert, detection_results) do
    case validate_threshold(alert, detection_results) do
      :ok ->
        case trigger_alert(alert.id, detection_results) do
          {:ok, result} -> %{alert_id: alert.id, triggered: true, result: result}
          {:error, reason} -> %{alert_id: alert.id, triggered: false, error: reason}
        end

      {:threshold_not_met, _} ->
        %{alert_id: alert.id, triggered: false, reason: "threshold_not_met"}
    end
  end

  defp broadcast_alert_event(notification_data) do
    # Broadcast to tenant-specific alert channel
    Phoenix.PubSub.broadcast(
      AppAiDrift.PubSub,
      "alerts:#{notification_data.tenant_id}",
      {:alert_triggered, notification_data}
    )

    # Also broadcast to general drift channel for visibility
    Phoenix.PubSub.broadcast(
      AppAiDrift.PubSub,
      "drift:#{notification_data.tenant_id}",
      {:alert_triggered, notification_data}
    )

    require Logger

    Logger.info(
      "Broadcast alert for system #{notification_data.system_id}, tenant #{notification_data.tenant_id}"
    )
  end
end
