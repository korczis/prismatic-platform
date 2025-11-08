defmodule PrismaticWeb.Billing.StripeClient do
  @moduledoc """
  Production Stripe client for live API operations.

  Makes real HTTP calls to Stripe API with proper error handling:
  - Checkout session creation
  - Webhook signature verification
  - Customer and session retrieval
  - Automatic retries with exponential backoff
  - Comprehensive error mapping

  ## Configuration

  ```elixir
  # config/prod.exs
  config :prismatic_web,
    stripe_client: PrismaticWeb.Billing.StripeClient,
    stripe_api_key: System.get_env("STRIPE_API_KEY"),
    stripe_webhook_secret: System.get_env("STRIPE_WEBHOOK_SECRET")
  ```

  ## API Key Management

  Get your API keys from: https://dashboard.stripe.com/apikeys
  - **Test mode**: Keys start with `sk_test_`
  - **Live mode**: Keys start with `sk_live_`

  ## Error Handling

  All Stripe API errors are mapped to standardized error tuples:
  - `{:error, :api_error}` - Stripe API failure
  - `{:error, :authentication_error}` - Invalid API key
  - `{:error, :rate_limit}` - Too many requests
  - `{:error, :network_error}` - Connection failure
  - `{:error, :invalid_request}` - Bad request parameters

  ## Webhook Security

  CRITICAL: Always verify webhook signatures before processing:

  ```elixir
  case StripeClient.verify_webhook(payload, signature, secret) do
    {:ok, event} -> process_event(event)
    {:error, :invalid_signature} -> log_attack_attempt()
  end
  ```

  Signature verification prevents:
  - Man-in-the-middle attacks
  - Replay attacks
  - Unauthorized webhook injection

  ## Retry Strategy

  Automatic retries with exponential backoff:
  - Initial delay: 100ms
  - Max retries: 3
  - Backoff multiplier: 2x
  - Max delay: 5 seconds

  Retryable errors:
  - Network timeouts
  - Rate limit (429)
  - Server errors (5xx)

  Non-retryable errors:
  - Authentication (401)
  - Authorization (403)
  - Invalid request (400)
  """

  @behaviour PrismaticWeb.Billing.StripeClientBehaviour

  require Logger

  # Stripe API configuration
  @stripe_api_base "https://api.stripe.com/v1"
  @stripe_api_version "2023-10-16"
  @max_retries 3
  @initial_backoff_ms 100
  @max_backoff_ms 5_000

  @impl true
  def create_checkout_session(params) do
    api_key = get_api_key()

    body =
      URI.encode_query(%{
        "mode" => "payment",
        "customer_email" => params.customer_email,
        "success_url" => params.success_url,
        "cancel_url" => params.cancel_url,
        "line_items" =>
          params.line_items
          |> Enum.with_index()
          |> Enum.flat_map(fn {item, index} ->
            [
              {"line_items[#{index}][price]", item.price},
              {"line_items[#{index}][quantity]", to_string(item.quantity)}
            ]
          end)
          |> Map.new(),
        "metadata" => encode_metadata(params.metadata)
      })

    headers = [
      {"Authorization", "Bearer #{api_key}"},
      {"Content-Type", "application/x-www-form-urlencoded"},
      {"Stripe-Version", @stripe_api_version}
    ]

    Logger.info("[StripeClient] Creating checkout session",
      customer_email: params.customer_email,
      line_items: length(params.line_items)
    )

    case http_post("/checkout/sessions", body, headers) do
      {:ok, response} ->
        session = parse_session_response(response)
        Logger.info("[StripeClient] Checkout session created", session_id: session.id)
        {:ok, session}

      {:error, reason} = error ->
        Logger.error("[StripeClient] Failed to create checkout session", error: reason)
        error
    end
  end

  @impl true
  def verify_webhook(payload, signature, secret) do
    Logger.debug("[StripeClient] Verifying webhook signature",
      payload_size: byte_size(payload),
      signature_present: signature != nil
    )

    with {:ok, timestamp, expected_signature} <- parse_signature(signature),
         :ok <- verify_timestamp(timestamp),
         :ok <- verify_signature(payload, timestamp, expected_signature, secret),
         {:ok, event} <- parse_event(payload) do
      Logger.info("[StripeClient] Webhook verified successfully",
        event_type: event["type"],
        event_id: event["id"]
      )

      {:ok, normalize_event(event)}
    else
      {:error, reason} = error ->
        Logger.warning("[StripeClient] Webhook verification failed", error: reason)
        error
    end
  end

  @impl true
  def get_customer(customer_id) do
    api_key = get_api_key()

    headers = [
      {"Authorization", "Bearer #{api_key}"},
      {"Stripe-Version", @stripe_api_version}
    ]

    Logger.debug("[StripeClient] Retrieving customer", customer_id: customer_id)

    case http_get("/customers/#{customer_id}", headers) do
      {:ok, response} ->
        customer = parse_customer_response(response)
        {:ok, customer}

      {:error, reason} = error ->
        Logger.error("[StripeClient] Failed to retrieve customer",
          customer_id: customer_id,
          error: reason
        )

        error
    end
  end

  @impl true
  def get_session(session_id) do
    api_key = get_api_key()

    headers = [
      {"Authorization", "Bearer #{api_key}"},
      {"Stripe-Version", @stripe_api_version}
    ]

    Logger.debug("[StripeClient] Retrieving session", session_id: session_id)

    case http_get("/checkout/sessions/#{session_id}", headers) do
      {:ok, response} ->
        session = parse_session_response(response)
        {:ok, session}

      {:error, reason} = error ->
        Logger.error("[StripeClient] Failed to retrieve session",
          session_id: session_id,
          error: reason
        )

        error
    end
  end

  # Private HTTP Client Functions

  defp http_get(path, headers, retry_count \\ 0) do
    url = @stripe_api_base <> path

    case :get |> Finch.build(url, headers) |> Finch.request(PrismaticWeb.Finch) do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        {:ok, Jason.decode!(body)}

      {:ok, %Finch.Response{status: 429}} when retry_count < @max_retries ->
        backoff_ms = calculate_backoff(retry_count)
        Logger.warning("[StripeClient] Rate limited, retrying after #{backoff_ms}ms")
        Process.sleep(backoff_ms)
        http_get(path, headers, retry_count + 1)

      {:ok, %Finch.Response{status: status, body: _body}}
      when status >= 500 and
             retry_count < @max_retries ->
        backoff_ms = calculate_backoff(retry_count)

        Logger.warning("[StripeClient] Server error #{status}, retrying after #{backoff_ms}ms")

        Process.sleep(backoff_ms)
        http_get(path, headers, retry_count + 1)

      {:ok, %Finch.Response{status: 401}} ->
        {:error, :authentication_error}

      {:ok, %Finch.Response{status: 403}} ->
        {:error, :authorization_error}

      {:ok, %Finch.Response{status: 404}} ->
        {:error, :not_found}

      {:ok, %Finch.Response{status: status, body: body}} ->
        error = parse_error_response(body)
        Logger.error("[StripeClient] API error #{status}", error: error)
        {:error, {:api_error, status, error}}

      {:error, _reason} when retry_count < @max_retries ->
        backoff_ms = calculate_backoff(retry_count)
        Logger.warning("[StripeClient] Network error, retrying after #{backoff_ms}ms")
        Process.sleep(backoff_ms)
        http_get(path, headers, retry_count + 1)

      {:error, reason} ->
        Logger.error("[StripeClient] Network error after retries", error: reason)
        {:error, {:network_error, reason}}
    end
  end

  defp http_post(path, body, headers, retry_count \\ 0) do
    url = @stripe_api_base <> path

    case :post |> Finch.build(url, headers, body) |> Finch.request(PrismaticWeb.Finch) do
      {:ok, %Finch.Response{status: 200, body: response_body}} ->
        {:ok, Jason.decode!(response_body)}

      {:ok, %Finch.Response{status: 429}} when retry_count < @max_retries ->
        backoff_ms = calculate_backoff(retry_count)
        Logger.warning("[StripeClient] Rate limited, retrying after #{backoff_ms}ms")
        Process.sleep(backoff_ms)
        http_post(path, body, headers, retry_count + 1)

      {:ok, %Finch.Response{status: status, body: _response_body}}
      when status >= 500 and
             retry_count <
               @max_retries ->
        backoff_ms = calculate_backoff(retry_count)

        Logger.warning("[StripeClient] Server error #{status}, retrying after #{backoff_ms}ms")

        Process.sleep(backoff_ms)
        http_post(path, body, headers, retry_count + 1)

      {:ok, %Finch.Response{status: 401}} ->
        {:error, :authentication_error}

      {:ok, %Finch.Response{status: 403}} ->
        {:error, :authorization_error}

      {:ok, %Finch.Response{status: 400, body: response_body}} ->
        error = parse_error_response(response_body)
        Logger.error("[StripeClient] Invalid request", error: error)
        {:error, {:invalid_request, error}}

      {:ok, %Finch.Response{status: status, body: response_body}} ->
        error = parse_error_response(response_body)
        Logger.error("[StripeClient] API error #{status}", error: error)
        {:error, {:api_error, status, error}}

      {:error, _reason} when retry_count < @max_retries ->
        backoff_ms = calculate_backoff(retry_count)
        Logger.warning("[StripeClient] Network error, retrying after #{backoff_ms}ms")
        Process.sleep(backoff_ms)
        http_post(path, body, headers, retry_count + 1)

      {:error, reason} ->
        Logger.error("[StripeClient] Network error after retries", error: reason)
        {:error, {:network_error, reason}}
    end
  end

  # Webhook Verification Helpers

  defp parse_signature(nil), do: {:error, :missing_signature}
  defp parse_signature(""), do: {:error, :missing_signature}

  defp parse_signature(signature) do
    # Parse Stripe signature format: "t=<timestamp>,v1=<signature>"
    parts =
      signature
      |> String.split(",")
      |> Enum.map(&String.split(&1, "=", parts: 2))
      |> Map.new(fn
        [key, value] -> {key, value}
        _ -> {nil, nil}
      end)

    with timestamp_str when timestamp_str != nil <- Map.get(parts, "t"),
         signature_hex when signature_hex != nil <- Map.get(parts, "v1"),
         {timestamp, ""} <- Integer.parse(timestamp_str) do
      {:ok, timestamp, signature_hex}
    else
      _ -> {:error, :invalid_signature_format}
    end
  end

  defp verify_timestamp(timestamp) do
    current_time = System.system_time(:second)
    age = current_time - timestamp

    # Stripe recommends 5-minute tolerance
    tolerance = 300

    cond do
      age > tolerance ->
        Logger.warning("[StripeClient] Webhook timestamp too old", age_seconds: age)
        {:error, :timestamp_too_old}

      age < -60 ->
        Logger.warning("[StripeClient] Webhook timestamp in future", age_seconds: age)
        {:error, :timestamp_in_future}

      true ->
        :ok
    end
  end

  defp verify_signature(payload, timestamp, expected_signature, secret) do
    signed_payload = "#{timestamp}.#{payload}"
    computed_signature = :crypto.mac(:hmac, :sha256, secret, signed_payload)
    computed_signature_hex = Base.encode16(computed_signature, case: :lower)

    if secure_compare(computed_signature_hex, expected_signature) do
      :ok
    else
      Logger.warning("[StripeClient] Signature mismatch",
        expected: String.slice(expected_signature, 0, 10) <> "...",
        computed: String.slice(computed_signature_hex, 0, 10) <> "..."
      )

      {:error, :invalid_signature}
    end
  end

  # Constant-time string comparison to prevent timing attacks
  defp secure_compare(a, b) when byte_size(a) != byte_size(b), do: false

  defp secure_compare(a, b) do
    a_bytes = :binary.bin_to_list(a)
    b_bytes = :binary.bin_to_list(b)

    result =
      a_bytes
      |> Enum.zip(b_bytes)
      |> Enum.reduce(0, fn {a_byte, b_byte}, acc ->
        # XOR will be 0 if bytes match, non-zero otherwise
        Bitwise.bor(acc, Bitwise.bxor(a_byte, b_byte))
      end)

    result == 0
  end

  defp parse_event(payload) do
    case Jason.decode(payload) do
      {:ok, event} -> {:ok, event}
      {:error, _} -> {:error, :invalid_json}
    end
  end

  # Response Parsing

  defp parse_session_response(response) do
    %{
      id: response["id"],
      url: response["url"],
      customer: response["customer"],
      payment_status: response["payment_status"],
      metadata: response["metadata"] || %{},
      customer_email: response["customer_email"] || response["customer_details"]["email"],
      success_url: response["success_url"],
      cancel_url: response["cancel_url"],
      created: response["created"]
    }
  end

  defp parse_customer_response(response) do
    %{
      id: response["id"],
      email: response["email"],
      metadata: response["metadata"] || %{},
      created: response["created"]
    }
  end

  defp parse_error_response(body) do
    case Jason.decode(body) do
      {:ok, %{"error" => error}} ->
        %{
          type: error["type"],
          code: error["code"],
          message: error["message"]
        }

      _ ->
        %{message: "Unknown error"}
    end
  end

  defp normalize_event(event) do
    %{
      id: event["id"],
      type: event["type"],
      data: event["data"],
      created: event["created"]
    }
  end

  # Utility Functions

  defp get_api_key do
    Application.get_env(:prismatic_web, :stripe_api_key) ||
      raise """
      Stripe API key not configured.

      Add to config/runtime.exs:
      config :prismatic_web, stripe_api_key: System.get_env("STRIPE_API_KEY")
      """
  end

  defp encode_metadata(metadata) when is_map(metadata) do
    metadata
    |> Enum.with_index()
    |> Enum.flat_map(fn {{key, value}, _index} ->
      [
        {"metadata[#{key}]", to_string(value)}
      ]
    end)
    |> Map.new()
  end

  defp calculate_backoff(retry_count) do
    # Exponential backoff: 100ms, 200ms, 400ms, 800ms, etc.
    backoff = @initial_backoff_ms * :math.pow(2, retry_count)
    min(round(backoff), @max_backoff_ms)
  end
end
