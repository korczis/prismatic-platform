defmodule Hawkeye.Billing.DodoClient do
  @moduledoc """
  HTTP client for Dodo Payments API using Req.

  Provides a production-ready interface to Dodo Payments with:
  - Environment-aware base URL switching
  - Bearer token authentication
  - Structured error handling and normalization
  - Comprehensive request/response logging
  """

  require Logger

  defmodule ConfigError do
    @moduledoc """
    Raised when the Dodo Payments API key is missing or misconfigured.
    """
    defexception [:message]
  end

  @type checkout_params :: %{
          user_id: String.t(),
          workspace_id: String.t(),
          price_id: String.t(),
          customer_email: String.t(),
          success_url: String.t(),
          cancel_url: String.t(),
          metadata: map()
        }

  @type checkout_response :: %{
          checkout_url: String.t(),
          checkout_id: String.t()
        }

  @type usage_report :: %{
          type: String.t(),
          data: map()
        }

  # Client API

  @doc """
  Creates a checkout session with Dodo Payments.

  ## Parameters
  - params: Checkout parameters including customer info and URLs

  ## Returns
  - {:ok, %{checkout_url: String.t(), checkout_id: String.t()}}
  - {:error, term()}

  ## Examples

      iex> params = %{
      ...>   user_id: "usr_123",
      ...>   workspace_id: "ws_456",
      ...>   price_id: "price_professional_monthly",
      ...>   customer_email: "customer@example.com",
      ...>   success_url: "https://app.example.com/billing/success",
      ...>   cancel_url: "https://app.example.com/billing/cancel",
      ...>   metadata: %{}
      ...> }
      iex> DodoClient.create_checkout(params)
      {:ok, %{checkout_url: "https://checkout.dodo...", checkout_id: "cs_123"}}
  """
  @spec create_checkout(checkout_params()) ::
          {:ok, checkout_response()} | {:error, term()}
  def create_checkout(params) do
    Logger.info("[DodoClient] Creating checkout session",
      user_id: params.user_id,
      workspace_id: params.workspace_id,
      customer_email: params.customer_email
    )

    request_body = %{
      product_cart: [
        %{
          product_id: params.price_id,
          quantity: 1
        }
      ],
      customer: params.customer_email,
      return_url: params.success_url,
      # Optional fields
      billing_address: nil,
      confirm: false,
      allowed_payment_method_types: nil,
      metadata: build_metadata(params)
    }

    case make_request(:post, "/checkouts", request_body) do
      {:ok, %{status: status, body: body}} when status in 200..299 ->
        case extract_checkout_response(body) do
          {:ok, response} ->
            Logger.info("[DodoClient] Checkout session created successfully",
              checkout_id: response.checkout_id,
              user_id: params.user_id
            )

            {:ok, response}

          {:error, reason} = error ->
            Logger.error("[DodoClient] Failed to parse checkout response",
              body_keys: if(is_map(body), do: Map.keys(body), else: "non_map"),
              error: classify_billing_error(reason)
            )

            error
        end

      {:ok, %{status: status, body: body}} ->
        error = normalize_api_error(status, body)

        Logger.error("[DodoClient] Checkout creation failed",
          status: status,
          error: classify_billing_error(error),
          user_id: params.user_id
        )

        {:error, error}

      {:error, reason} = error ->
        Logger.error("[DodoClient] HTTP request failed",
          error: classify_billing_error(reason),
          user_id: params.user_id
        )

        error
    end
  end

  @doc """
  Reports usage data to Dodo Payments for billing purposes.

  ## Parameters
  - usage_report: Usage data including type and details

  ## Returns
  - {:ok, response} on successful reporting
  - {:error, term()} on failure

  ## Examples

      iex> usage_report = %{
      ...>   type: "usage.enrichment",
      ...>   data: %{
      ...>     workspace_id: "ws_123",
      ...>     enrichment_type: :ip_info,
      ...>     usage: %{used: 15, limit: 100, remaining: 85},
      ...>     timestamp: "2025-12-28T10:00:00Z",
      ...>     unit_cost: 0.01
      ...>   }
      ...> }
      iex> DodoClient.report_usage(usage_report)
      {:ok, %{status: "received"}}
  """
  @spec report_usage(usage_report()) :: {:ok, map()} | {:error, term()}
  def report_usage(usage_report) do
    Logger.debug("[DodoClient] Reporting usage to Dodo",
      type: usage_report.type,
      workspace_id: get_in(usage_report, [:data, :workspace_id])
    )

    case make_request(:post, "/usage/report", usage_report) do
      {:ok, %{status: status, body: body}} when status in 200..299 ->
        Logger.debug("[DodoClient] Usage reported successfully",
          response_keys: if(is_map(body), do: Map.keys(body), else: "non_map")
        )

        {:ok, body}

      {:ok, %{status: status, body: body}} ->
        error = normalize_api_error(status, body)

        Logger.warning("[DodoClient] Usage reporting failed",
          status: status,
          error: classify_billing_error(error)
        )

        {:error, error}

      {:error, reason} = error ->
        Logger.error("[DodoClient] HTTP request failed for usage reporting",
          error: classify_billing_error(reason)
        )

        error
    end
  end

  # Private Functions

  defp make_request(method, path, body) do
    url = build_url(path)
    headers = build_headers()

    request_opts = [
      method: method,
      url: url,
      headers: headers,
      json: body,
      retry: :transient,
      retry_log_level: :debug,
      retry_delay: 1000,
      max_retries: 3
    ]

    Logger.debug("[DodoClient] Making HTTP request",
      method: method,
      url: url,
      headers: sanitize_headers(headers),
      body: sanitize_body(body)
    )

    case Req.request(request_opts) do
      {:ok, response} ->
        Logger.debug("[DodoClient] HTTP response received",
          status: response.status,
          headers: Map.keys(response.headers),
          body_size: body_size(response.body)
        )

        {:ok, response}

      {:error, exception} ->
        Logger.error("[DodoClient] HTTP request exception",
          exception: classify_billing_error(exception),
          method: method,
          url: url
        )

        {:error, {:http_error, exception}}
    end
  end

  defp build_url(path) do
    base_url = get_base_url()
    base_url <> path
  end

  defp get_base_url do
    environment = Application.get_env(:hawkeye, :dodo_payments_environment, "test_mode")

    case environment do
      "live_mode" -> "https://live.dodopayments.com"
      _ -> "https://test.dodopayments.com"
    end
  end

  defp build_headers do
    api_key = get_api_key()

    [
      {"authorization", "Bearer #{api_key}"},
      {"content-type", "application/json"},
      {"accept", "application/json"},
      {"user-agent", "Hawkeye-Billing/1.0.0 Elixir/#{System.version()}"}
    ]
  end

  defp get_api_key do
    case Application.get_env(:hawkeye, :dodo_payments_api_key) do
      nil ->
        raise ConfigError,
          message: """
          Dodo Payments API key not configured.

          Add to your configuration:

              config :hawkeye,
                dodo_payments_api_key: System.get_env("DODO_PAYMENTS_API_KEY"),
                dodo_payments_environment: System.get_env("DODO_PAYMENTS_ENVIRONMENT", "test_mode")

          Set environment variables:
              export DODO_PAYMENTS_API_KEY=dodo_test_xxxxxxxxxxxxxxxx
              export DODO_PAYMENTS_ENVIRONMENT=test_mode  # or live_mode
          """

      api_key when is_binary(api_key) ->
        api_key

      invalid ->
        raise ConfigError,
          message:
            "Invalid Dodo Payments API key configuration (expected binary, got #{typeof(invalid)})"
    end
  end

  defp build_metadata(params) do
    %{
      provider: "dodo",
      platform: "hawkeye",
      user_id: params.user_id,
      workspace_id: params.workspace_id,
      created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      integration_version: "1.0.0"
    }
    |> Map.merge(params.metadata || %{})
  end

  defp extract_checkout_response(body) do
    case body do
      %{"session_id" => session_id, "checkout_url" => checkout_url}
      when is_binary(session_id) and is_binary(checkout_url) ->
        {:ok,
         %{
           checkout_url: checkout_url,
           checkout_id: session_id
         }}

      %{} ->
        {:error, {:invalid_response_format, body}}

      _ ->
        {:error, {:invalid_response_type, body}}
    end
  end

  defp normalize_api_error(status, body) when is_map(body) do
    error_message =
      case body do
        %{"error" => %{"message" => message}} -> message
        %{"message" => message} -> message
        %{"error" => message} when is_binary(message) -> message
        _ -> "Unknown API error"
      end

    error_code =
      case body do
        %{"error" => %{"code" => code}} -> code
        %{"code" => code} -> code
        _ -> nil
      end

    %{
      type: :api_error,
      status: status,
      message: error_message,
      code: error_code,
      raw_response: body
    }
  end

  defp normalize_api_error(status, body) do
    %{
      type: :api_error,
      status: status,
      message: "HTTP #{status} error",
      code: nil,
      raw_response: body
    }
  end

  # Utility functions for logging

  defp sanitize_headers(headers) do
    Enum.map(headers, fn
      {"authorization", _value} -> {"authorization", "[REDACTED]"}
      {key, value} -> {key, value}
    end)
  end

  defp sanitize_body(nil), do: nil

  defp sanitize_body(body) when is_map(body) do
    body
    |> Map.drop(["api_key", "secret"])
    |> Map.update("customer", nil, fn
      email when is_binary(email) -> mask_email(email)
      other -> other
    end)
  end

  defp sanitize_body(_body), do: "[BINARY_DATA]"

  defp mask_email(email) when is_binary(email) do
    case String.split(email, "@") do
      [local, domain] when byte_size(local) > 2 ->
        masked_local = String.first(local) <> "***" <> String.last(local)
        "#{masked_local}@#{domain}"

      _ ->
        "***@***"
    end
  end

  defp body_size(body) when is_map(body), do: "#{map_size(body)} keys"
  defp body_size(body) when is_binary(body), do: "#{byte_size(body)} bytes"
  defp body_size(_), do: "unknown"

  defp classify_billing_error(%{__exception__: true} = e),
    do: e.__struct__ |> Module.split() |> List.last()

  defp classify_billing_error({:api_error, code, _msg}), do: "api_error:#{code}"
  defp classify_billing_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_billing_error(_reason), do: "unknown_billing_error"

  defp typeof(v) when is_atom(v), do: "atom"
  defp typeof(v) when is_integer(v), do: "integer"
  defp typeof(v) when is_list(v), do: "list"
  defp typeof(v) when is_tuple(v), do: "tuple"
  defp typeof(v) when is_map(v), do: "map"
  defp typeof(_), do: "other"
end
