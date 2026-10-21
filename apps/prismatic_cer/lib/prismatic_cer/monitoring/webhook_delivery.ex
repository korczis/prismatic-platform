defmodule PrismaticCer.Monitoring.WebhookDelivery do
  @moduledoc """
  Webhook notification delivery system with retry logic.

  Implements reliable webhook delivery with:
  - Exponential backoff retry
  - Configurable timeout handling
  - Delivery status tracking
  - Telemetry integration

  ## Features

  - Async delivery with Task supervision
  - Retry with exponential backoff (up to 5 retries)
  - Delivery receipts stored in ETS
  - Dead letter queue for failed deliveries
  - HMAC signature for security

  ## Delivery Flow

  ```
  Alert Generated
       |
       v
  +------------------+
  | Queue Delivery   |
  +------------------+
       |
       v
  +------------------+     +------------------+
  | HTTP POST        | --> | Success: Store   |
  +------------------+     | Receipt          |
       |                   +------------------+
       | Failure
       v
  +------------------+
  | Retry with       |
  | Backoff          |
  +------------------+
       |
       | Max Retries Exceeded
       v
  +------------------+
  | Dead Letter      |
  | Queue            |
  +------------------+
  ```
  """

  alias PrismaticCer.Cache

  require Logger

  @type delivery_id :: String.t()
  @type webhook_url :: String.t()
  @type payload :: map()
  @type delivery_opts :: keyword()

  @type delivery_result :: %{
          delivery_id: delivery_id(),
          status: :delivered | :failed | :pending,
          attempts: non_neg_integer(),
          response_code: integer() | nil,
          error: term() | nil,
          delivered_at: DateTime.t() | nil
        }

  # Retry configuration
  @max_retries 5
  @base_backoff_ms 1_000
  @max_backoff_ms 60_000
  @default_timeout_ms 10_000

  # SECURITY (P0): previously a bare hardcoded literal
  # ("prismatic_cer_webhook_secret") shared by every deployment — reachable
  # in prod. This secret HMAC-signs outbound compliance-alert webhook
  # payloads that customer endpoints trust for authenticity; a known
  # literal lets anyone with repo read access forge CER/NIS2 webhook
  # deliveries. Only :dev/:test get an insecure, clearly-labeled fallback;
  # every other environment raises.

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Delivers a webhook notification asynchronously.

  ## Parameters

  - `webhook_url` - Target URL for the webhook
  - `payload` - Map containing the notification data
  - `opts` - Options:
    - `:timeout` - Request timeout in ms (default: 10_000)
    - `:sync` - Wait for delivery result (default: false)
    - `:priority` - Delivery priority (:high, :normal, :low)

  ## Returns

  - `{:ok, delivery_id}` - Delivery queued (async mode)
  - `{:ok, delivery_result}` - Delivery result (sync mode)
  - `{:error, reason}` - Error with reason
  """
  @spec deliver(webhook_url(), payload(), delivery_opts()) ::
          {:ok, delivery_id() | delivery_result()} | {:error, term()}
  def deliver(webhook_url, payload, opts \\ []) do
    delivery_id = generate_delivery_id()
    sync = Keyword.get(opts, :sync, false)

    # Validate URL
    case validate_webhook_url(webhook_url) do
      :ok ->
        if sync do
          # Synchronous delivery
          result = do_deliver(delivery_id, webhook_url, payload, opts, 0)
          {:ok, result}
        else
          # Asynchronous delivery
          Task.Supervisor.start_child(
            PrismaticCer.TaskSupervisor,
            fn -> do_deliver(delivery_id, webhook_url, payload, opts, 0) end
          )

          {:ok, delivery_id}
        end

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e ->
      Logger.error("Webhook delivery failed to start: #{inspect(e)}")
      {:error, {:delivery_start_failed, e}}
  end

  @doc """
  Delivers a batch of notifications to a webhook.

  Aggregates multiple alerts into a single delivery to prevent webhook spam.
  """
  @spec deliver_batch(webhook_url(), [payload()], delivery_opts()) ::
          {:ok, delivery_id()} | {:error, term()}
  def deliver_batch(webhook_url, payloads, opts \\ []) when is_list(payloads) do
    aggregated_payload = %{
      event: "cer_monitoring_alerts_batch",
      alerts: payloads,
      count: length(payloads),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    deliver(webhook_url, aggregated_payload, opts)
  end

  @doc """
  Gets the delivery status for a delivery ID.
  """
  @spec get_delivery_status(delivery_id()) :: {:ok, delivery_result()} | {:error, :not_found}
  def get_delivery_status(delivery_id) do
    case Cache.get(:cer_monitoring, "delivery:#{delivery_id}") do
      {:ok, result} -> {:ok, result}
      :miss -> {:error, :not_found}
    end
  end

  @doc """
  Lists all pending deliveries.
  """
  @spec list_pending_deliveries() :: [delivery_result()]
  def list_pending_deliveries do
    Cache.entries(:cer_monitoring)
    |> Enum.filter(fn {key, _} -> String.starts_with?(to_string(key), "delivery:") end)
    |> Enum.map(fn {_, result} -> result end)
    |> Enum.filter(&(&1.status == :pending))
  end

  @doc """
  Lists failed deliveries in the dead letter queue.
  """
  @spec list_dead_letters() :: [delivery_result()]
  def list_dead_letters do
    Cache.entries(:cer_monitoring)
    |> Enum.filter(fn {key, _} -> String.starts_with?(to_string(key), "dead_letter:") end)
    |> Enum.map(fn {_, result} -> result end)
  end

  @doc """
  Retries a failed delivery from the dead letter queue.
  """
  @spec retry_dead_letter(delivery_id()) :: {:ok, delivery_id()} | {:error, term()}
  def retry_dead_letter(delivery_id) do
    case Cache.get(:cer_monitoring, "dead_letter:#{delivery_id}") do
      {:ok, %{webhook_url: url, payload: payload}} ->
        # Remove from dead letter queue
        Cache.delete(:cer_monitoring, "dead_letter:#{delivery_id}")

        # Attempt re-delivery
        deliver(url, payload)

      :miss ->
        {:error, :not_found}
    end
  end

  # ============================================================================
  # Private Functions - Delivery
  # ============================================================================

  defp do_deliver(delivery_id, webhook_url, payload, opts, attempt) do
    timeout = Keyword.get(opts, :timeout, @default_timeout_ms)

    # Store pending status
    update_delivery_status(delivery_id, %{
      delivery_id: delivery_id,
      status: :pending,
      attempts: attempt + 1,
      response_code: nil,
      error: nil,
      delivered_at: nil,
      webhook_url: webhook_url,
      payload: payload
    })

    # Prepare request
    json_payload = Jason.encode!(payload)

    # Signing can refuse outright when :webhook_hmac_secret is unconfigured
    # outside dev/test — see missing_hmac_secret_fallback/1, which raises there
    # by design. On the default async path this runs in an UNLINKED task
    # started after the :pending status was already written, so letting the
    # raise escape kills the task silently and strands the delivery at
    # :pending forever: never retried, and invisible to list_dead_letters/0,
    # unlike every other failure path in this module.
    #
    # Record it the way a client error is recorded — :failed, dead-lettered,
    # logged — then stop. The refusal to sign is preserved; only its
    # observability changes.
    case safe_signature(json_payload) do
      {:ok, signature} ->
        deliver_signed(
          delivery_id,
          webhook_url,
          payload,
          opts,
          attempt,
          json_payload,
          signature,
          timeout
        )

      {:error, reason} ->
        result = %{
          delivery_id: delivery_id,
          status: :failed,
          attempts: attempt + 1,
          response_code: nil,
          error: {:signing_failed, reason},
          delivered_at: nil
        }

        update_delivery_status(delivery_id, result)
        add_to_dead_letter(delivery_id, webhook_url, payload, result)
        Logger.error("Webhook delivery failed (cannot sign): #{delivery_id} — #{reason}")
        result
    end
  end

  # RuntimeError specifically: missing_hmac_secret_fallback/1 refuses via
  # `raise "..."`, which produces a RuntimeError. Anything else raised here is
  # not a signing refusal and must not be recorded as one.
  @spec safe_signature(binary()) :: {:ok, String.t()} | {:error, String.t()}
  defp safe_signature(json_payload) do
    {:ok, generate_signature(json_payload)}
  rescue
    e in RuntimeError -> {:error, Exception.message(e)}
  end

  defp deliver_signed(
         delivery_id,
         webhook_url,
         payload,
         opts,
         attempt,
         json_payload,
         signature,
         timeout
       ) do
    headers = [
      {"content-type", "application/json"},
      {"x-cer-signature", signature},
      {"x-cer-delivery-id", delivery_id},
      {"x-cer-attempt", to_string(attempt + 1)},
      {"user-agent", "PrismaticCER/1.0"}
    ]

    # Make HTTP request
    case Req.post(webhook_url, body: json_payload, headers: headers, receive_timeout: timeout) do
      {:ok, %{status: status}} when status in 200..299 ->
        result = %{
          delivery_id: delivery_id,
          status: :delivered,
          attempts: attempt + 1,
          response_code: status,
          error: nil,
          delivered_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        update_delivery_status(delivery_id, result)
        Logger.debug("Webhook delivered successfully: #{delivery_id} (#{status})")

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_cer, :webhook, :delivered],
          %{duration: 0, attempts: attempt + 1},
          %{delivery_id: delivery_id, status: status}
        )

        result

      {:ok, %{status: status}} when status in 400..499 ->
        # Client error - don't retry
        result = %{
          delivery_id: delivery_id,
          status: :failed,
          attempts: attempt + 1,
          response_code: status,
          error: {:client_error, status},
          delivered_at: nil
        }

        update_delivery_status(delivery_id, result)
        add_to_dead_letter(delivery_id, webhook_url, payload, result)
        Logger.warning("Webhook delivery failed (client error): #{delivery_id} (#{status})")
        result

      {:ok, %{status: status}} ->
        # Server error - retry
        handle_retry(delivery_id, webhook_url, payload, opts, attempt, {:server_error, status})

      {:error, %Req.TransportError{reason: reason}} ->
        handle_retry(delivery_id, webhook_url, payload, opts, attempt, {:transport_error, reason})

      {:error, reason} ->
        handle_retry(delivery_id, webhook_url, payload, opts, attempt, reason)
    end
  end

  defp handle_retry(delivery_id, webhook_url, payload, opts, attempt, error) do
    if attempt + 1 < @max_retries do
      backoff = calculate_backoff(attempt)

      Logger.debug(
        "Webhook retry #{attempt + 2}/#{@max_retries} for #{delivery_id} after #{backoff}ms"
      )

      # Emit retry telemetry
      :telemetry.execute(
        [:prismatic_cer, :webhook, :retry],
        %{attempt: attempt + 1, backoff_ms: backoff},
        %{delivery_id: delivery_id, error: error}
      )

      # Use receive-based timeout instead of Process.sleep for OTP compliance
      receive do
      after
        backoff -> do_deliver(delivery_id, webhook_url, payload, opts, attempt + 1)
      end
    else
      result = %{
        delivery_id: delivery_id,
        status: :failed,
        attempts: attempt + 1,
        response_code: nil,
        error: error,
        delivered_at: nil
      }

      update_delivery_status(delivery_id, result)
      add_to_dead_letter(delivery_id, webhook_url, payload, result)

      Logger.warning("Webhook delivery failed after #{@max_retries} retries: #{delivery_id}")

      # Emit failure telemetry
      :telemetry.execute(
        [:prismatic_cer, :webhook, :failed],
        %{attempts: attempt + 1},
        %{delivery_id: delivery_id, error: error}
      )

      result
    end
  end

  # ============================================================================
  # Private Functions - Status Management
  # ============================================================================

  defp update_delivery_status(delivery_id, result) do
    # Store for 7 days
    Cache.put(:cer_monitoring, "delivery:#{delivery_id}", result, ttl: 7 * 86_400)
  end

  defp add_to_dead_letter(delivery_id, webhook_url, payload, result) do
    dead_letter = %{
      delivery_id: delivery_id,
      webhook_url: webhook_url,
      payload: payload,
      result: result,
      added_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Store for 30 days
    Cache.put(:cer_monitoring, "dead_letter:#{delivery_id}", dead_letter, ttl: 30 * 86_400)
  end

  # ============================================================================
  # Private Functions - Helpers
  # ============================================================================

  defp generate_delivery_id do
    "WH-#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}-#{:rand.uniform(999_999) |> Integer.to_string() |> String.pad_leading(6, "0")}"
  end

  defp generate_signature(payload) do
    :crypto.mac(:hmac, :sha256, hmac_secret(), payload)
    |> Base.encode16(case: :lower)
  end

  @spec hmac_secret() :: String.t() | no_return()
  defp hmac_secret do
    case Application.get_env(:prismatic_cer, :webhook_hmac_secret) do
      secret when is_binary(secret) and byte_size(secret) > 0 ->
        secret

      _ ->
        missing_hmac_secret_fallback()
    end
  end

  # `dev_or_test?` is an explicit param (defaulting to the real check) so
  # the raise branch — the actual fail-closed guarantee this fix provides —
  # can be exercised by a test. Under `mix test`, `Mix.env()` is always
  # `:test`, so dev_or_test_env?() itself can never return false during a
  # test run; without this seam the raise branch would be permanently
  # untestable.
  @spec missing_hmac_secret_fallback(boolean() | nil) :: String.t() | no_return()
  defp missing_hmac_secret_fallback(dev_or_test? \\ nil)

  defp missing_hmac_secret_fallback(nil) do
    missing_hmac_secret_fallback(dev_or_test_env?())
  end

  defp missing_hmac_secret_fallback(true) do
    Logger.warning(
      "No :webhook_hmac_secret configured for prismatic_cer — using an " <>
        "insecure, non-persistent development default. Set config " <>
        ":prismatic_cer, :webhook_hmac_secret, sourced from a secure " <>
        "secret (e.g. CER_WEBHOOK_HMAC_SECRET) before deploying."
    )

    "insecure-dev-test-only-cer-webhook-hmac-secret"
  end

  defp missing_hmac_secret_fallback(false) do
    raise """
    :webhook_hmac_secret not configured for PrismaticCer.Monitoring.WebhookDelivery.
    Set config :prismatic_cer, :webhook_hmac_secret, sourced from a
    secure secret via config/runtime.exs. CER/NIS2 compliance webhook
    deliveries must not be signed with a secret anyone can read from
    source.
    """
  end

  # Release-safe environment check: Mix is unloaded in compiled releases, so
  # Mix.env/0 must never be called unguarded at runtime (would crash in prod).
  #
  # :allow_insecure_signing_fallback exists so the refusal-to-sign branch is
  # reachable through the public deliver/3 path. Under `mix test` Mix.env() is
  # always :test, so without it the behaviour that matters most — an unsignable
  # delivery being dead-lettered rather than stranded at :pending — could only
  # be asserted by calling a private function that never enters do_deliver/5.
  #
  # Combined with `and`, NEVER `or` and never as a standalone override. The flag
  # can only ever make this STRICTER:
  #
  #   test sets false   false and true   = false  -> raise branch reachable
  #   prod sets true    true  and false  = false  -> still strict; cannot weaken
  #   unset             true  and env    = env    -> unchanged behaviour
  #
  # Letting the flag win outright would mean `allow_insecure_signing_fallback:
  # true` in production selects missing_hmac_secret_fallback(true), which returns
  # the in-tree literal — reopening through a config knob exactly the hardcoded
  # signing secret that 0219c16e4c removed, inside the commit meant to fail
  # closed. The `and` is the whole guarantee; do not rewrite it as a case.
  @spec dev_or_test_env?() :: boolean()
  defp dev_or_test_env? do
    Application.get_env(:prismatic_cer, :allow_insecure_signing_fallback, true) and
      mix_env_is_dev_or_test?()
  end

  @spec mix_env_is_dev_or_test?() :: boolean()
  defp mix_env_is_dev_or_test? do
    if Code.ensure_loaded?(Mix) and function_exported?(Mix, :env, 0) do
      Mix.env() in [:dev, :test]
    else
      System.get_env("MIX_ENV") in ["dev", "test"]
    end
  end

  if Mix.env() == :test do
    @doc false
    @spec __test_hmac_secret__() :: String.t()
    def __test_hmac_secret__, do: hmac_secret()

    # Exercises the actual fail-closed raise branch — see the comment on
    # missing_hmac_secret_fallback/1 for why dev_or_test_env?() alone
    # cannot be forced to false under `mix test`.
    @doc false
    @spec __test_missing_hmac_secret_fallback_raises__() :: no_return()
    def __test_missing_hmac_secret_fallback_raises__, do: missing_hmac_secret_fallback(false)
  end

  defp calculate_backoff(attempt) do
    backoff = (@base_backoff_ms * :math.pow(2, attempt)) |> round()
    # Add jitter (0-25% of backoff)
    jitter = :rand.uniform(max(1, div(backoff, 4)))
    min(backoff + jitter, @max_backoff_ms)
  end

  defp validate_webhook_url(url) when is_binary(url) do
    uri = URI.parse(url)

    cond do
      uri.scheme not in ["http", "https"] ->
        {:error, :invalid_scheme}

      is_nil(uri.host) or uri.host == "" ->
        {:error, :missing_host}

      # Block localhost/private IPs in production (security)
      Application.get_env(:prismatic_cer, :env, :dev) == :prod and private_host?(uri.host) ->
        {:error, :private_host_not_allowed}

      true ->
        :ok
    end
  end

  defp validate_webhook_url(_), do: {:error, :invalid_url}

  defp private_host?(host) do
    host in ["localhost", "127.0.0.1", "0.0.0.0"] or
      String.starts_with?(host, "192.168.") or
      String.starts_with?(host, "10.") or
      String.starts_with?(host, "172.16.") or
      String.ends_with?(host, ".local")
  end
end
