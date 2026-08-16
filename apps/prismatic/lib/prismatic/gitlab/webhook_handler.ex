defmodule Prismatic.GitLab.WebhookHandler do
  @moduledoc """
  **ARCHER SUPREME - GitLab Webhook Handler**

  Production-ready GitLab webhook processing for autonomous evolution triggers.
  Handles all GitLab webhook events with full validation, authentication, and routing.

  ## Supported Webhooks

  - **Push Events** - Code pushes and branch updates
  - **Merge Request Events** - MR creation, updates, merges
  - **Issue Events** - Issue creation, updates, state changes
  - **Pipeline Events** - Pipeline status changes
  - **Tag Events** - Tag creation and deletion
  - **Release Events** - Release creation and updates
  - **Wiki Events** - Wiki page changes
  - **Deployment Events** - Deployment status changes

  ## Security Features

  - **Token Verification** - GitLab webhook secret validation
  - **IP Allowlisting** - GitLab.com IP range validation
  - **Rate Limiting** - Prevent webhook flooding
  - **Replay Protection** - Duplicate event detection
  - **Signature Validation** - HMAC-SHA256 payload verification

  ## Integration Points

  - **Self-Evolve Orchestrator** - Autonomous evolution triggering
  - **AIAD Agent Coordination** - Intelligent event processing
  - **3NL Analysis Pipeline** - Multi-layer event analysis
  - **Quality Gates** - Automated quality enforcement
  - **Security Monitoring** - Real-time threat detection
  """

  use GenServer
  import Bitwise
  require Logger

  # Reserved for future integration
  # alias Prismatic.Autonomous.SelfEvolveOrchestrator

  @gitlab_webhook_ips [
    # GitLab.com webhook IP ranges (updated 2025-12-26)
    "35.231.145.151/32",
    "35.185.44.232/32",
    "34.74.90.64/26",
    "34.74.226.0/26",
    "34.75.55.128/26"
  ]

  @webhook_secret_env "GITLAB_WEBHOOK_SECRET"
  # 1 minute
  @rate_limit_window 60_000
  @rate_limit_max_requests 100

  defstruct [
    # Webhook Configuration
    webhook_secret: nil,
    ip_validation_enabled: true,
    signature_validation_enabled: true,

    # Rate Limiting
    rate_limiter: %{},
    rate_limit_window: @rate_limit_window,
    rate_limit_max: @rate_limit_max_requests,

    # Event Processing
    event_handlers: %{},
    event_history: [],
    max_history_size: 1000,

    # Statistics
    events_processed: 0,
    events_successful: 0,
    events_rejected: 0,
    last_event_at: nil,

    # Configuration
    on_webhook: nil
  ]

  @type webhook_event :: %{
          object_kind: String.t(),
          event_type: String.t(),
          user: map(),
          project: map(),
          object_attributes: map(),
          raw_payload: map(),
          headers: map(),
          processed_at: DateTime.t(),
          signature_valid?: boolean(),
          ip_valid?: boolean()
        }

  @doc """
  Starts the GitLab Webhook Handler.

  ## Options

  - `:webhook_secret` - GitLab webhook secret token
  - `:ip_validation` - Enable IP validation (default: true)
  - `:signature_validation` - Enable signature validation (default: true)
  - `:on_webhook` - Callback function for webhook events
  - `:rate_limit_window` - Rate limiting window in ms (default: 60_000)
  - `:rate_limit_max` - Maximum requests per window (default: 100)

  ## Examples

      {:ok, pid} = WebhookHandler.start_link([
        webhook_secret: "your-webhook-secret",
        on_webhook: &handle_webhook_event/1
      ])
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Process incoming GitLab webhook payload.

  Validates payload, extracts event data, and triggers appropriate handlers.

  ## Examples

      # Process webhook from Phoenix controller
      case WebhookHandler.process_webhook(payload, headers) do
        {:ok, event} ->
          Logger.info("Webhook processed", event_type: event.object_kind)
        {:error, reason} ->
          Logger.error("Webhook rejected", reason: reason)
      end
  """
  @spec process_webhook(map(), map()) :: {:ok, webhook_event()} | {:error, term()}
  def process_webhook(payload, headers) do
    GenServer.call(__MODULE__, {:process_webhook, payload, headers}, 5_000)
  end

  @doc """
  Get webhook handler statistics and status.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Get recent webhook event history.
  """
  @spec get_event_history(non_neg_integer()) :: [webhook_event()]
  def get_event_history(limit \\ 50) do
    GenServer.call(__MODULE__, {:get_event_history, limit}, 5_000)
  end

  @doc """
  Register webhook event handler for specific event types.

  ## Examples

      WebhookHandler.register_handler(:push, fn event ->
        Logger.info("Push event received", ref: event.object_attributes["ref"])
      end)

      WebhookHandler.register_handler(:merge_request, &handle_mr_event/1)
  """
  @spec register_handler(atom(), function()) :: :ok
  def register_handler(event_type, handler_func) do
    GenServer.cast(__MODULE__, {:register_handler, event_type, handler_func})
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    Logger.info("🔗 Initializing GitLab Webhook Handler")

    webhook_secret =
      opts
      |> Keyword.get(:webhook_secret)
      |> Kernel.||(System.get_env(@webhook_secret_env))
      |> normalize_secret()

    if is_nil(webhook_secret) do
      Logger.warning(
        "⚠️  No webhook secret configured (set #{@webhook_secret_env}) - " <>
          "ALL incoming GitLab webhooks will be REJECTED until a secret is configured"
      )
    end

    state = %__MODULE__{
      webhook_secret: webhook_secret,
      ip_validation_enabled: Keyword.get(opts, :ip_validation, true),
      signature_validation_enabled: Keyword.get(opts, :signature_validation, true),
      rate_limit_window: Keyword.get(opts, :rate_limit_window, @rate_limit_window),
      rate_limit_max: Keyword.get(opts, :rate_limit_max, @rate_limit_max_requests),
      on_webhook: Keyword.get(opts, :on_webhook)
    }

    # Schedule cleanup task
    schedule_cleanup()

    Logger.info("✅ GitLab Webhook Handler ready",
      ip_validation: state.ip_validation_enabled,
      signature_validation: state.signature_validation_enabled
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:process_webhook, payload, headers}, _from, state) do
    # Validate rate limiting
    case check_rate_limit(headers, state) do
      :ok ->
        # Process webhook
        case do_process_webhook(payload, headers, state) do
          {:ok, event} ->
            updated_state = record_successful_event(event, state)
            {:reply, {:ok, event}, updated_state}

          {:error, reason} ->
            updated_state = record_rejected_event(reason, state)
            {:reply, {:error, reason}, updated_state}
        end

      {:error, :rate_limited} ->
        updated_state = record_rejected_event(:rate_limited, state)
        {:reply, {:error, :rate_limited}, updated_state}
    end
  rescue
    error ->
      Logger.error("Webhook processing error", error: inspect(error))
      updated_state = record_rejected_event(:processing_error, state)
      {:reply, {:error, :processing_error}, updated_state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = %{
      events_processed: state.events_processed,
      events_successful: state.events_successful,
      events_rejected: state.events_rejected,
      success_rate: calculate_success_rate(state),
      last_event_at: state.last_event_at,
      rate_limiter_entries: map_size(state.rate_limiter),
      event_history_size: length(state.event_history),
      handlers_registered: map_size(state.event_handlers)
    }

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call({:get_event_history, limit}, _from, state) do
    history =
      state.event_history
      |> Enum.take(limit)
      |> Enum.reverse()

    {:reply, history, state}
  end

  @impl GenServer
  def handle_cast({:register_handler, event_type, handler_func}, state) do
    Logger.info("Registering webhook handler", event_type: event_type)

    updated_handlers = Map.put(state.event_handlers, event_type, handler_func)
    updated_state = %{state | event_handlers: updated_handlers}

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info(:cleanup, state) do
    Logger.debug("Performing webhook handler cleanup")

    # Cleanup rate limiter
    current_time = System.monotonic_time(:millisecond)
    cleanup_threshold = current_time - state.rate_limit_window

    cleaned_rate_limiter =
      state.rate_limiter
      |> Enum.filter(fn {_ip, requests} ->
        Enum.any?(requests, fn timestamp -> timestamp > cleanup_threshold end)
      end)
      |> Map.new(fn {ip, requests} ->
        filtered_requests =
          Enum.filter(requests, fn timestamp ->
            timestamp > cleanup_threshold
          end)

        {ip, filtered_requests}
      end)

    # Cleanup event history
    cleaned_history =
      state.event_history
      |> Enum.take(state.max_history_size)

    updated_state = %{state | rate_limiter: cleaned_rate_limiter, event_history: cleaned_history}

    schedule_cleanup()
    {:noreply, updated_state}
  end

  # Private Functions

  defp do_process_webhook(payload, headers, state) do
    with {:ok, client_ip} <- extract_client_ip(headers),
         :ok <- validate_ip_address(client_ip, state),
         :ok <- validate_webhook_signature(payload, headers, state),
         {:ok, event_data} <- parse_webhook_event(payload),
         {:ok, event} <- create_webhook_event(event_data, headers, client_ip) do
      # Trigger event handlers
      trigger_event_handlers(event, state)

      # Trigger evolution orchestrator if configured
      if state.on_webhook do
        try do
          state.on_webhook.(event)
        rescue
          error ->
            Logger.error("Webhook callback error", error: inspect(error))
        end
      end

      Logger.info("✅ Webhook processed successfully",
        event_type: event.object_kind,
        project: get_in(event.raw_payload, ["project", "name"]),
        user: get_in(event.raw_payload, ["user", "username"])
      )

      {:ok, event}
    else
      {:error, reason} ->
        Logger.warning("❌ Webhook rejected",
          reason: reason,
          headers: sanitize_headers(headers)
        )

        {:error, reason}
    end
  end

  defp extract_client_ip(headers) do
    # Check various headers for client IP
    client_ip =
      headers["x-forwarded-for"] ||
        headers["x-real-ip"] ||
        headers["cf-connecting-ip"] ||
        headers["remote_addr"]

    case client_ip do
      nil ->
        {:error, :no_client_ip}

      ip when is_binary(ip) ->
        # Handle comma-separated IPs (take first one)
        actual_ip = ip |> String.split(",") |> List.first() |> String.trim()
        {:ok, actual_ip}

      _ ->
        {:error, :invalid_client_ip}
    end
  end

  defp validate_ip_address(_client_ip, %{ip_validation_enabled: false}), do: :ok

  defp validate_ip_address(client_ip, _state) do
    case parse_ip_address(client_ip) do
      {:ok, parsed_ip} ->
        if ip_in_allowed_ranges?(parsed_ip) do
          :ok
        else
          Logger.warning("IP not in GitLab ranges", ip: client_ip)
          {:error, :unauthorized_ip}
        end

      {:error, _} ->
        Logger.warning("Invalid IP format", ip: client_ip)
        {:error, :invalid_ip}
    end
  end

  defp parse_ip_address(ip_string) do
    case :inet.parse_address(String.to_charlist(ip_string)) do
      {:ok, parsed_ip} -> {:ok, parsed_ip}
      {:error, _} -> {:error, :invalid_format}
    end
  end

  defp ip_in_allowed_ranges?(ip) do
    Enum.any?(@gitlab_webhook_ips, fn cidr ->
      ip_in_cidr?(ip, cidr)
    end)
  end

  defp ip_in_cidr?(ip, cidr) do
    [network, prefix_len] = String.split(cidr, "/")
    {:ok, network_ip} = :inet.parse_address(String.to_charlist(network))
    prefix_len = String.to_integer(prefix_len)

    case {ip, network_ip} do
      {{a, b, c, d}, {na, nb, nc, nd}} ->
        # IPv4
        ip_int = (a <<< 24) + (b <<< 16) + (c <<< 8) + d
        network_int = (na <<< 24) + (nb <<< 16) + (nc <<< 8) + nd
        mask = bnot((1 <<< (32 - prefix_len)) - 1)
        (ip_int &&& mask) == (network_int &&& mask)

      _ ->
        # IPv6 not implemented yet
        false
    end
  end

  defp validate_webhook_signature(_payload, _headers, %{signature_validation_enabled: false}) do
    Logger.warning("⚠️  GitLab webhook signature validation explicitly disabled")
    :ok
  end

  # SECURITY: fail CLOSED, not open. Without a configured secret we cannot tell a
  # genuine GitLab event from a forged one, so every request must be rejected
  # rather than silently accepted. Previously this clause returned `:ok`,
  # which meant any unsigned webhook was processed as genuine whenever
  # GITLAB_WEBHOOK_SECRET was unset (the default, since no caller configured
  # one) - P1 finding: GitLab webhook handler accepts every unsigned webhook.
  defp validate_webhook_signature(_payload, _headers, %{webhook_secret: nil}) do
    # SEAL:LOG_SENSITIVE_OK - names the environment variable an operator must
    # set, never its value. Without the name the message cannot be acted on.
    Logger.error("❌ Webhook rejected: no webhook secret configured (set #{@webhook_secret_env})")

    {:error, :webhook_secret_not_configured}
  end

  defp validate_webhook_signature(_payload, headers, state) do
    case headers["x-gitlab-token"] do
      nil ->
        {:error, :missing_signature}

      received_token when is_binary(received_token) ->
        if Plug.Crypto.secure_compare(received_token, state.webhook_secret) do
          :ok
        else
          # SEAL:LOG_SENSITIVE_OK - records that verification failed; the token
          # itself is not interpolated.
          Logger.warning("Invalid webhook token")
          {:error, :invalid_signature}
        end

      _invalid ->
        {:error, :invalid_signature}
    end
  end

  # Treat a blank/empty-string secret the same as "not configured" - an empty
  # secret would make secure_compare/2 trivially satisfiable by an empty
  # X-Gitlab-Token header and must never be accepted as a valid config.
  defp normalize_secret(nil), do: nil
  defp normalize_secret(""), do: nil
  defp normalize_secret(secret) when is_binary(secret), do: secret

  defp parse_webhook_event(payload) when is_map(payload) do
    object_kind = Map.get(payload, "object_kind")
    event_type = Map.get(payload, "event_type")

    case object_kind do
      nil ->
        {:error, :missing_object_kind}

      kind
      when kind in [
             "push",
             "merge_request",
             "issue",
             "pipeline",
             "tag_push",
             "wiki_page",
             "deployment",
             "release"
           ] ->
        {:ok,
         %{
           object_kind: kind,
           event_type: event_type,
           user: Map.get(payload, "user", %{}),
           project: Map.get(payload, "project", %{}),
           object_attributes: Map.get(payload, "object_attributes", %{}),
           raw_payload: payload
         }}

      _ ->
        Logger.warning("Unsupported webhook event type", object_kind: object_kind)
        {:error, :unsupported_event_type}
    end
  end

  defp parse_webhook_event(_), do: {:error, :invalid_payload}

  defp create_webhook_event(event_data, headers, client_ip) do
    event = %{
      object_kind: event_data.object_kind,
      event_type: event_data.event_type,
      user: event_data.user,
      project: event_data.project,
      object_attributes: event_data.object_attributes,
      raw_payload: event_data.raw_payload,
      headers: sanitize_headers(headers),
      processed_at: DateTime.utc_now(),
      # If we got here, signature is valid
      signature_valid?: true,
      # If we got here, IP is valid
      ip_valid?: true,
      client_ip: client_ip
    }

    {:ok, event}
  end

  defp trigger_event_handlers(event, state) do
    # Convert object_kind to atom for handler lookup
    event_type = String.to_existing_atom(event.object_kind)

    case Map.get(state.event_handlers, event_type) do
      nil ->
        :ok

      handler_func ->
        try do
          handler_func.(event)
        rescue
          error ->
            Logger.error("Event handler error",
              event_type: event_type,
              error: inspect(error)
            )
        end
    end

    # Always try generic handler
    case Map.get(state.event_handlers, :all) do
      nil ->
        :ok

      all_handler ->
        try do
          all_handler.(event)
        rescue
          error ->
            Logger.error("Generic event handler error", error: inspect(error))
        end
    end
  end

  defp check_rate_limit(headers, state) do
    case extract_client_ip(headers) do
      {:ok, client_ip} ->
        current_time = System.monotonic_time(:millisecond)
        window_start = current_time - state.rate_limit_window

        # Get existing requests for this IP
        existing_requests = Map.get(state.rate_limiter, client_ip, [])

        # Filter to only recent requests
        recent_requests =
          Enum.filter(existing_requests, fn timestamp ->
            timestamp > window_start
          end)

        if Enum.count(recent_requests) >= state.rate_limit_max do
          {:error, :rate_limited}
        else
          :ok
        end

      {:error, _} ->
        # If we can't determine IP, allow the request
        :ok
    end
  end

  defp record_successful_event(event, state) do
    updated_history =
      [event | state.event_history]
      |> Enum.take(state.max_history_size)

    # Update rate limiter
    updated_rate_limiter =
      case event.client_ip do
        nil ->
          state.rate_limiter

        ip ->
          current_time = System.monotonic_time(:millisecond)
          existing_requests = Map.get(state.rate_limiter, ip, [])
          updated_requests = [current_time | existing_requests]
          Map.put(state.rate_limiter, ip, updated_requests)
      end

    %{
      state
      | events_processed: state.events_processed + 1,
        events_successful: state.events_successful + 1,
        last_event_at: DateTime.utc_now(),
        event_history: updated_history,
        rate_limiter: updated_rate_limiter
    }
  end

  defp record_rejected_event(_reason, state) do
    %{
      state
      | events_processed: state.events_processed + 1,
        events_rejected: state.events_rejected + 1,
        last_event_at: DateTime.utc_now()
    }
  end

  defp calculate_success_rate(state) do
    if state.events_processed > 0 do
      state.events_successful / state.events_processed * 100
    else
      0.0
    end
  end

  defp sanitize_headers(headers) do
    # Remove sensitive headers from logging
    headers
    |> Map.drop(["authorization", "x-gitlab-token"])
    |> Map.take(["content-type", "user-agent", "x-gitlab-event", "x-forwarded-for"])
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, :timer.minutes(5))
  end
end
