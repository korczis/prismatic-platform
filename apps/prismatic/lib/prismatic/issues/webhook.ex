defmodule Prismatic.Issues.Webhook do
  @moduledoc """
  Webhook integration for issue tracking events.

  ## Overview

  Sends HTTP webhooks on issue events:

  - Issue lifecycle (created, updated, completed)
  - Status transitions
  - Sync completion
  - Pipeline triggers

  ## Configuration

      config :prismatic, Prismatic.Issues.Webhook,
        enabled: true,
        url: "https://hooks.example.com/issues",
        secret: "webhook-secret", # SEAL:HARDCODED_OK
        events: [:created, :completed, :transitioned],
        retry_attempts: 3,
        timeout: 5_000

  ## Payload Format

  ```json
  {
    "event": "issue.completed",
    "timestamp": "2025-12-10T10:30:00Z",
    "issue": {
      "id": "uuid",
      "hierarchical_id": "L1.2.3",
      "title": "Implement feature",
      "status": "done",
      "priority": "p1",
      "labels": ["implementation"],
      "progress_percent": 100,
      "estimated_minutes": 60,
      "actual_minutes": 55
    },
    "metadata": {
      "source": "cli",
      "user": "system"
    }
  }
  ```

  ## Security

  Webhooks are signed using HMAC-SHA256:

  ```
  X-Webhook-Signature: sha256=<hex-encoded-signature>
  X-Webhook-Timestamp: <unix-timestamp>
  ```

  ## Usage

      # Send webhook for issue
      Webhook.send(:completed, issue)

      # Send with custom metadata
      Webhook.send(:transitioned, issue, %{from: :todo, to: :in_progress})

      # Verify incoming webhook
      Webhook.verify_signature(payload, signature, timestamp)
  """

  use GenServer
  require Logger

  alias Prismatic.Issues.Issue

  @default_config %{
    enabled: false,
    url: nil,
    secret: nil,
    events: [:created, :completed, :transitioned],
    retry_attempts: 3,
    retry_delay: 1_000,
    timeout: 5_000
  }

  @type event_type ::
          :created | :updated | :transitioned | :completed | :blocked | :sync_completed

  # Client API

  @doc """
  Starts the webhook GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Sends a webhook for an issue event.

  ## Events

  - `:created` - Issue was created
  - `:updated` - Issue fields were updated
  - `:transitioned` - Issue status changed
  - `:completed` - Issue was marked done
  - `:blocked` - Issue was blocked
  - `:sync_completed` - External sync completed
  """
  @spec send(event_type(), Issue.t() | map(), map()) :: :ok | {:error, term()}
  def send(event, issue_or_data, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:send, event, issue_or_data, metadata}, 10_000)
  end

  @doc """
  Sends a webhook asynchronously (fire-and-forget).
  """
  @spec send_async(event_type(), Issue.t() | map(), map()) :: :ok
  def send_async(event, issue_or_data, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:send_async, event, issue_or_data, metadata})
  end

  @doc """
  Verifies a webhook signature.

  Used for receiving webhooks from external systems.
  """
  @spec verify_signature(binary(), String.t(), integer()) :: :ok | {:error, :invalid_signature}
  def verify_signature(payload, signature, timestamp) do
    config = get_config()
    secret = Map.get(config, :secret)

    if secret do
      expected_signature = compute_signature(payload, timestamp, secret)

      if Plug.Crypto.secure_compare(signature, expected_signature) do
        :ok
      else
        {:error, :invalid_signature}
      end
    else
      # No secret configured, skip verification
      :ok
    end
  end

  @doc """
  Gets current webhook configuration.
  """
  @spec get_config() :: map()
  def get_config do
    GenServer.call(__MODULE__, :get_config, 5_000)
  end

  @doc """
  Updates webhook configuration at runtime.
  """
  @spec update_config(map()) :: :ok
  def update_config(new_config) do
    GenServer.call(__MODULE__, {:update_config, new_config}, 10_000)
  end

  @doc """
  Tests webhook connectivity.
  """
  @spec test() :: {:ok, map()} | {:error, term()}
  def test do
    GenServer.call(__MODULE__, :test, 10_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    config =
      @default_config
      |> Map.merge(Application.get_env(:prismatic, __MODULE__, %{}) |> Map.new())
      |> Map.merge(Map.new(opts))

    state = %{
      config: config,
      pending: [],
      sent_count: 0,
      error_count: 0
    }

    Logger.info("[Webhook] Started (enabled: #{config.enabled})")

    {:ok, state}
  end

  @impl true
  def handle_call({:send, event, issue_or_data, metadata}, _from, state) do
    result = do_send(event, issue_or_data, metadata, state.config)

    new_state =
      case result do
        :ok -> %{state | sent_count: state.sent_count + 1}
        {:error, _} -> %{state | error_count: state.error_count + 1}
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:get_config, _from, state) do
    {:reply, state.config, state}
  end

  @impl true
  def handle_call({:update_config, new_config}, _from, state) do
    updated_config = Map.merge(state.config, new_config)
    {:reply, :ok, %{state | config: updated_config}}
  end

  @impl true
  def handle_call(:test, _from, state) do
    result = do_test(state.config)
    {:reply, result, state}
  end

  @impl true
  def handle_cast({:send_async, event, issue_or_data, metadata}, state) do
    Task.start(fn ->
      do_send(event, issue_or_data, metadata, state.config)
    end)

    {:noreply, state}
  end

  # Private functions

  defp do_send(event, issue_or_data, metadata, config) do
    if config.enabled and event in config.events and config.url do
      payload = build_payload(event, issue_or_data, metadata)
      send_with_retry(config.url, payload, config)
    else
      :ok
    end
  end

  defp do_test(config) do
    if config.url do
      payload = %{
        event: "test",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        message: "Webhook connectivity test"
      }

      case send_request(config.url, payload, config) do
        {:ok, response} ->
          {:ok, %{status: response.status, body: response.body}}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :no_url_configured}
    end
  end

  defp build_payload(event, %Issue{} = issue, metadata) do
    %{
      event: "issue.#{event}",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      issue: %{
        id: issue.id,
        hierarchical_id: issue.hierarchical_id,
        title: issue.title,
        description: issue.description,
        status: issue.status,
        priority: issue.priority,
        labels: issue.labels,
        progress_percent: issue.progress_percent,
        estimated_minutes: issue.estimated_minutes,
        actual_minutes: issue.actual_minutes,
        assignee: issue.assignee,
        external_id: issue.external_id,
        external_url: issue.external_url
      },
      metadata: metadata
    }
  end

  defp build_payload(event, data, metadata) when is_map(data) do
    %{
      event: "issue.#{event}",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      data: data,
      metadata: metadata
    }
  end

  defp send_with_retry(url, payload, config, attempt \\ 1) do
    case send_request(url, payload, config) do
      {:ok, %{status: status}} when status in 200..299 ->
        Logger.debug("[Webhook] Sent successfully to #{url}")
        :ok

      {:ok, %{status: status, body: body}} ->
        Logger.warning("[Webhook] Received #{status} from #{url}: #{inspect(body)}")

        if attempt < config.retry_attempts do
          # Non-blocking delay using receive/after for responsiveness
          receive do
          after
            config.retry_delay * attempt -> :ok
          end

          send_with_retry(url, payload, config, attempt + 1)
        else
          {:error, {:http_error, status, body}}
        end

      {:error, reason} ->
        Logger.error("[Webhook] Failed to send to #{url}: #{inspect(reason)}")

        if attempt < config.retry_attempts do
          # Non-blocking delay using receive/after for responsiveness
          receive do
          after
            config.retry_delay * attempt -> :ok
          end

          send_with_retry(url, payload, config, attempt + 1)
        else
          {:error, reason}
        end
    end
  end

  defp send_request(url, payload, config) do
    timestamp = System.system_time(:second)
    json_payload = Jason.encode!(payload)

    headers = [
      {"Content-Type", "application/json"},
      {"X-Webhook-Timestamp", to_string(timestamp)}
    ]

    headers =
      if config.secret do
        signature = compute_signature(json_payload, timestamp, config.secret)
        [{"X-Webhook-Signature", "sha256=#{signature}"} | headers]
      else
        headers
      end

    Req.post(url,
      headers: headers,
      body: json_payload,
      receive_timeout: config.timeout
    )
  end

  defp compute_signature(payload, timestamp, secret) do
    message = "#{timestamp}.#{payload}"

    :crypto.mac(:hmac, :sha256, secret, message)
    |> Base.encode16(case: :lower)
  end
end
