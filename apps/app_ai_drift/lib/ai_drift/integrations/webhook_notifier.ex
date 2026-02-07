defmodule AppAiDrift.Integrations.WebhookNotifier do
  @moduledoc """
  Webhook notifications for drift alerts with real HTTP delivery.
  Implements retry logic, persistence, and delivery tracking.
  """

  use GenServer
  require Logger

  alias AppAiDrift.Repo
  alias AppAiDrift.Schemas.WebhookDelivery

  @max_retries 3
  # Exponential backoff in milliseconds
  @retry_delays [1_000, 2_000, 4_000]
  # 5 seconds
  @http_timeout 5_000

  # Client API

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    # Schedule periodic retry of failed webhooks
    schedule_retry_check()

    {:ok, %{webhooks: [], pending: []}}
  end

  @doc """
  Notify drift event to all configured webhooks.
  """
  def notify_drift(drift_event) do
    GenServer.cast(__MODULE__, {:notify, drift_event})
  end

  @doc """
  Send a webhook notification with retry logic and persistence.
  """
  @spec send_notification(binary(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def send_notification(webhook_url, notification_data, opts \\ []) do
    GenServer.call(__MODULE__, {:send_notification, webhook_url, notification_data, opts})
  end

  @doc """
  Add a webhook URL to the notification list.
  """
  def add_webhook(webhook_url) do
    GenServer.call(__MODULE__, {:add_webhook, webhook_url})
  end

  @doc """
  Remove a webhook URL from the notification list.
  """
  def remove_webhook(webhook_url) do
    GenServer.call(__MODULE__, {:remove_webhook, webhook_url})
  end

  @doc """
  List all configured webhooks.
  """
  def list_webhooks do
    GenServer.call(__MODULE__, :list_webhooks)
  end

  # Server Callbacks

  @impl true
  def handle_call({:send_notification, webhook_url, notification_data, _opts}, _from, state) do
    # Create delivery record
    delivery_attrs = %{
      webhook_url: webhook_url,
      payload: notification_data,
      status: "pending",
      attempts: 0
    }

    case Repo.insert(WebhookDelivery.changeset(%WebhookDelivery{}, delivery_attrs)) do
      {:ok, delivery} ->
        # Attempt immediate delivery
        result = attempt_delivery(delivery)
        {:reply, result, state}

      {:error, changeset} ->
        Logger.error("[WebhookNotifier] Failed to create delivery record: #{inspect(changeset)}")
        {:reply, {:error, changeset}, state}
    end
  end

  @impl true
  def handle_call({:add_webhook, webhook_url}, _from, state) do
    new_webhooks = Enum.uniq([webhook_url | state.webhooks])
    {:reply, :ok, %{state | webhooks: new_webhooks}}
  end

  @impl true
  def handle_call({:remove_webhook, webhook_url}, _from, state) do
    new_webhooks = Enum.reject(state.webhooks, &(&1 == webhook_url))
    {:reply, :ok, %{state | webhooks: new_webhooks}}
  end

  @impl true
  def handle_call(:list_webhooks, _from, state) do
    {:reply, {:ok, state.webhooks}, state}
  end

  @impl true
  def handle_cast({:notify, event}, state) do
    # Send to all configured webhooks asynchronously
    Enum.each(state.webhooks, fn webhook_url ->
      Task.start(fn ->
        send_notification(webhook_url, event)
      end)
    end)

    {:noreply, state}
  end

  @impl true
  def handle_info(:retry_failed_webhooks, state) do
    # Retry failed webhooks
    retry_failed_deliveries()

    # Schedule next check
    schedule_retry_check()

    {:noreply, state}
  end

  @impl true
  def handle_info({:retry_delivery, delivery_id}, state) do
    case Repo.get(WebhookDelivery, delivery_id) do
      nil ->
        Logger.warning("[WebhookNotifier] Delivery #{delivery_id} not found for retry")

      delivery ->
        attempt_delivery(delivery)
    end

    {:noreply, state}
  end

  # Private Functions

  defp attempt_delivery(delivery) do
    try do
      # Prepare request
      headers = [
        {"content-type", "application/json"},
        {"user-agent", "AppAiDrift/1.0"},
        {"x-ai-drift-delivery-id", to_string(delivery.id)},
        {"x-ai-drift-attempt", to_string(delivery.attempts + 1)}
      ]

      body = Jason.encode!(delivery.payload)

      # Make HTTP request using Req
      case Req.post(
             delivery.webhook_url,
             body: body,
             headers: headers,
             receive_timeout: @http_timeout,
             # We handle retries ourselves
             retry: false
           ) do
        {:ok, %{status: status} = response} when status >= 200 and status < 300 ->
          # Success - update delivery record
          delivery
          |> WebhookDelivery.success_changeset(status)
          |> Repo.update!()

          Logger.info(
            "[WebhookNotifier] Successfully delivered webhook to #{delivery.webhook_url} (#{status})"
          )

          {:ok,
           %{
             status: status,
             body: response.body,
             headers: response.headers,
             url: delivery.webhook_url,
             delivery_id: delivery.id
           }}

        {:ok, %{status: status} = response} ->
          # HTTP error response
          handle_delivery_failure(
            delivery,
            "HTTP #{status}: #{inspect(response.body)}",
            should_retry?(status)
          )

        {:error, reason} ->
          # Network or other error
          handle_delivery_failure(
            delivery,
            "Request failed: #{inspect(reason)}",
            true
          )
      end
    rescue
      error ->
        # Unexpected error
        handle_delivery_failure(
          delivery,
          "Unexpected error: #{inspect(error)}",
          true
        )
    end
  end

  defp handle_delivery_failure(delivery, error_message, should_retry) do
    if should_retry and delivery.attempts < @max_retries do
      # Calculate retry delay
      retry_delay = Enum.at(@retry_delays, delivery.attempts, 4_000)
      retry_after_seconds = div(retry_delay, 1_000)

      # Update delivery record with retry status
      delivery
      |> WebhookDelivery.failure_changeset(error_message, retry_after_seconds)
      |> Repo.update!()

      Logger.warning(
        "[WebhookNotifier] Delivery failed (attempt #{delivery.attempts + 1}/#{@max_retries}): #{error_message}. " <>
          "Retrying in #{retry_after_seconds}s"
      )

      # Schedule retry
      Process.send_after(self(), {:retry_delivery, delivery.id}, retry_delay)

      {:error, {:retrying, error_message}}
    else
      # Final failure
      delivery
      |> WebhookDelivery.failure_changeset(error_message)
      |> Repo.update!()

      Logger.error(
        "[WebhookNotifier] Delivery permanently failed after #{delivery.attempts} attempts: #{error_message}"
      )

      {:error, {:failed, error_message}}
    end
  end

  defp should_retry?(status_code) do
    # Retry on network errors and server errors, not on client errors
    status_code >= 500 or status_code == 408 or status_code == 429
  end

  defp retry_failed_deliveries do
    # Find deliveries that need retry
    import Ecto.Query

    now = DateTime.utc_now()

    deliveries_to_retry =
      WebhookDelivery
      |> where([d], d.status == "retrying")
      |> where([d], d.retry_after <= ^now or is_nil(d.retry_after))
      |> where([d], d.attempts < @max_retries)
      |> Repo.all()

    Enum.each(deliveries_to_retry, fn delivery ->
      Task.start(fn -> attempt_delivery(delivery) end)
    end)

    if length(deliveries_to_retry) > 0 do
      Logger.info("[WebhookNotifier] Retrying #{length(deliveries_to_retry)} failed deliveries")
    end
  end

  defp schedule_retry_check do
    # Check for failed webhooks every 30 seconds
    Process.send_after(self(), :retry_failed_webhooks, 30_000)
  end
end
