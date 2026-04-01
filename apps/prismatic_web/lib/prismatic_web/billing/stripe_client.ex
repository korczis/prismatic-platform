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

  alias Stripe.Webhook

  require Logger

  # Stripe API configuration
  @stripe_api_base "https://api.stripe.com/v1"
  @stripe_api_version "2023-10-16"
  @max_retries 3
  @initial_backoff_ms 100
  @max_backoff_ms 5_000

  @impl true
  @spec create_checkout_session(term()) :: {:ok, term()} | {:error, term()}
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
  @spec verify_webhook(term(), term(), term()) :: term()
  def verify_webhook(payload, signature, secret) do
    Logger.debug("[StripeClient] Verifying webhook signature via Stripe.Webhook",
      payload_size: byte_size(payload),
      signature_present: signature != nil
    )

    # Use the official Stripe library for secure webhook verification.
    # This handles parsing, timestamp validation, and signature checking.
    case Webhook.construct_event(payload, signature, secret) do
      {:ok, event} ->
        Logger.info("[StripeClient] Webhook verified successfully",
          event_type: event.type,
          event_id: event.id
        )

        # The event struct from the library is already in a good format.
        {:ok, event}

      {:error, %Stripe.Error{message: message} = error} ->
        Logger.warning("[StripeClient] Webhook verification failed",
          error_code: error.code,
          message: message
        )

        # Map Stripe errors to our internal error atoms
        reason =
          case error.code do
            "signature_verification_error" -> :invalid_signature
            _ -> {:stripe_error, error.code}
          end

        {:error, reason}

      {:error, reason} ->
        Logger.error("[StripeClient] Unknown webhook verification error", error: reason)
        {:error, :unknown_verification_error}
    end
  end

  @impl true
  @spec get_customer(term()) :: {:ok, term()} | {:error, term()}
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
  @spec get_session(term()) :: {:ok, term()} | {:error, term()}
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

    :get
    |> Finch.build(url, headers)
    |> Finch.request(PrismaticWeb.Finch)
    |> case do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        {:ok, Jason.decode!(body)}

      {:ok, %Finch.Response{status: 429}} when retry_count < @max_retries ->
        backoff_ms = calculate_backoff(retry_count)
        Logger.warning("[StripeClient] Rate limited, retrying after #{backoff_ms}ms")

        # ARCHER SUPREME FIX: Non-blocking retry backoff
        receive do
          {:stripe_retry_override} -> http_get(path, headers, retry_count + 1)
        after
          backoff_ms -> http_get(path, headers, retry_count + 1)
        end

      {:ok, %Finch.Response{status: status, body: _body}}
      when status >= 500 and
             retry_count < @max_retries ->
        backoff_ms = calculate_backoff(retry_count)

        Logger.warning("[StripeClient] Server error #{status}, retrying after #{backoff_ms}ms")

        # ARCHER SUPREME FIX: Non-blocking retry backoff
        receive do
          {:stripe_retry_override} -> http_get(path, headers, retry_count + 1)
        after
          backoff_ms -> http_get(path, headers, retry_count + 1)
        end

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

        # ARCHER SUPREME FIX: Non-blocking retry backoff
        receive do
          {:stripe_retry_override} -> http_get(path, headers, retry_count + 1)
        after
          backoff_ms -> http_get(path, headers, retry_count + 1)
        end

      {:error, reason} ->
        Logger.error("[StripeClient] Network error after retries", error: reason)
        {:error, {:network_error, reason}}
    end
  end

  defp http_post(path, body, headers, retry_count \\ 0) do
    url = @stripe_api_base <> path

    :post
    |> Finch.build(url, headers, body)
    |> Finch.request(PrismaticWeb.Finch)
    |> case do
      {:ok, %Finch.Response{status: 200, body: response_body}} ->
        {:ok, Jason.decode!(response_body)}

      {:ok, %Finch.Response{status: 429}} when retry_count < @max_retries ->
        backoff_ms = calculate_backoff(retry_count)
        Logger.warning("[StripeClient] Rate limited, retrying after #{backoff_ms}ms")

        # ARCHER SUPREME FIX: Non-blocking retry backoff
        receive do
          {:stripe_retry_override} -> http_post(path, body, headers, retry_count + 1)
        after
          backoff_ms -> http_post(path, body, headers, retry_count + 1)
        end

      {:ok, %Finch.Response{status: status, body: _response_body}}
      when status >= 500 and
             retry_count <
               @max_retries ->
        backoff_ms = calculate_backoff(retry_count)

        Logger.warning("[StripeClient] Server error #{status}, retrying after #{backoff_ms}ms")

        # ARCHER SUPREME FIX: Non-blocking retry backoff
        receive do
          {:stripe_retry_override} -> http_post(path, body, headers, retry_count + 1)
        after
          backoff_ms -> http_post(path, body, headers, retry_count + 1)
        end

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

        # ARCHER SUPREME FIX: Non-blocking retry backoff
        receive do
          {:stripe_retry_override} -> http_post(path, body, headers, retry_count + 1)
        after
          backoff_ms -> http_post(path, body, headers, retry_count + 1)
        end

      {:error, reason} ->
        Logger.error("[StripeClient] Network error after retries", error: reason)
        {:error, {:network_error, reason}}
    end
  end

  # Response Parsing

  defp parse_session_response(response) do
    customer_details = Map.get(response, "customer_details") || %{}

    %{
      id: Map.get(response, "id"),
      url: Map.get(response, "url"),
      customer: Map.get(response, "customer"),
      payment_status: Map.get(response, "payment_status"),
      metadata: Map.get(response, "metadata") || %{},
      customer_email: Map.get(response, "customer_email") || Map.get(customer_details, "email"),
      success_url: Map.get(response, "success_url"),
      cancel_url: Map.get(response, "cancel_url"),
      created: Map.get(response, "created")
    }
  end

  defp parse_customer_response(response) do
    %{
      id: Map.get(response, "id"),
      email: Map.get(response, "email"),
      metadata: Map.get(response, "metadata") || %{},
      created: Map.get(response, "created")
    }
  end

  defp parse_error_response(body) do
    case Jason.decode(body) do
      {:ok, %{"error" => error}} ->
        %{
          type: Map.get(error, "type"),
          code: Map.get(error, "code"),
          message: Map.get(error, "message")
        }

      _ ->
        %{message: "Unknown error"}
    end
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
