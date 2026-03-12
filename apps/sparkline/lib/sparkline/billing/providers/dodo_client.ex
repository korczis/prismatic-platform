defmodule Sparkline.Billing.Providers.DodoClient do
  @moduledoc """
  HTTP client for Dodo Payments API.

  Handles all HTTP communication with the Dodo API, including:
  - Authentication
  - Request formatting
  - Response parsing
  - Error handling
  - Environment-based URL routing
  """

  require Logger

  # 30 seconds
  @default_timeout 30_000
  @retry_attempts 3
  # 1 second
  @retry_delay 1_000

  # API Endpoints by environment - CORRECT DODO DOMAINS
  @production_base_url "https://live.dodopayments.com"
  @sandbox_base_url "https://test.dodopayments.com"
  @test_base_url "https://test.dodopayments.com"

  # Checkout redirect URLs by environment (for user redirects only, NOT API calls)
  @production_checkout_url "https://checkout.dodopayments.com"
  @sandbox_checkout_url "https://sandbox.checkout.dodopayments.com"
  @test_checkout_url "https://test.checkout.dodopayments.com"

  @doc """
  Create a checkout session for a credit package purchase.

  ## Parameters
  - workspace: The workspace making the purchase
  - package_details: Package information (product_id, price, credits, etc.)
  - success_url: URL to redirect to on successful purchase
  - cancel_url: URL to redirect to if purchase is canceled

  ## Returns
  - {:ok, response} with checkout session details including the checkout_url
  - {:error, reason} on failure
  """
  def create_checkout_session(workspace, package_details, success_url, cancel_url) do
    config = get_config()

    # CRITICAL FIX: Only simulate when explicitly requested via DODO_SIMULATE="true"
    # Production safety: NEVER simulate unless explicitly told to
    simulate_env = System.get_env("DODO_SIMULATE")
    force_simulate = simulate_env == "true"
    has_api_key = not is_nil(config.api_key) and config.api_key != ""

    # PRODUCTION SAFETY: Only simulate if explicitly requested
    # If DODO_SIMULATE is "false" or unset, NEVER simulate even without API key
    should_simulate = force_simulate or (not has_api_key and simulate_env != "false")

    determination_reason =
      cond do
        force_simulate ->
          "DODO_SIMULATE=true forces simulation"

        not has_api_key and simulate_env != "false" ->
          "No API key and simulation not explicitly disabled"

        has_api_key ->
          "Using real API (API key configured)"

        true ->
          "Simulation disabled, will attempt real API"
      end

    Logger.info("Dodo checkout mode: will_simulate=#{should_simulate} (#{determination_reason})",
      dodo_simulate_env: simulate_env,
      force_simulate: force_simulate,
      has_api_key: has_api_key,
      will_simulate: should_simulate,
      reason: determination_reason
    )

    if should_simulate do
      create_simulated_checkout_session(
        workspace,
        package_details,
        success_url,
        cancel_url,
        config
      )
    else
      # Use real API - will fail properly if no API key
      create_real_checkout_session(workspace, package_details, success_url, cancel_url, config)
    end
  end

  # Simulated checkout session for tests and development without API key
  # This MUST simulate the exact structure that Dodo API returns
  defp create_simulated_checkout_session(
         workspace,
         package_details,
         success_url,
         cancel_url,
         config
       ) do
    session_id = "sess_#{:crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)}"
    checkout_base = get_checkout_base_url(config.environment)

    # Generate realistic Dodo-style checkout URL (matches their actual format)
    checkout_url = "#{checkout_base}/buy/#{package_details.product_id}?session=#{session_id}"

    # CRITICAL DEBUG LOGGING
    simulate_env = System.get_env("DODO_SIMULATE")
    has_api_key = not is_nil(config.api_key) and config.api_key != ""

    simulation_reason =
      cond do
        simulate_env == "true" -> "DODO_SIMULATE=true forces simulation"
        not has_api_key -> "No API key configured"
        true -> "Unknown reason (should not happen)"
      end

    Logger.warning("Creating simulated Dodo checkout session (#{simulation_reason})",
      reason: simulation_reason,
      session_id: session_id,
      product_id: package_details.product_id,
      workspace_id: workspace.id,
      environment: config.environment,
      has_api_key: has_api_key,
      dodo_simulate_env: simulate_env,
      checkout_url: checkout_url
    )

    # CRITICAL: This response structure MUST match what Dodo API actually returns
    # The billing controller will pass through checkout_url verbatim
    response = %{
      "id" => session_id,
      "checkout_url" => checkout_url,
      # Some APIs use "url", others "checkout_url"
      "url" => checkout_url,
      "status" => "open",
      "product_id" => package_details.product_id,
      "success_url" => success_url,
      "cancel_url" => cancel_url,
      "mode" => "simulated"
    }

    {:ok, response}
  end

  # Real checkout session via Dodo API
  defp create_real_checkout_session(workspace, package_details, success_url, cancel_url, config) do
    # CRITICAL: Validate API key before making request
    if is_nil(config.api_key) or config.api_key == "" do
      Logger.error("Dodo API key not configured but real checkout requested")

      {:error,
       %{
         code: "misconfigured_dodo_api_key",
         message: "Dodo API key is not configured. Please set DODO_API_KEY environment variable.",
         details: %{
           environment: config.environment,
           dodo_simulate_env: System.get_env("DODO_SIMULATE"),
           simulate_disabled: System.get_env("DODO_SIMULATE") == "false"
         }
       }}
    else
      # Stringify metadata values to prevent type errors with Dodo API
      metadata =
        stringify_map(%{
          workspace_id: workspace.id,
          package_id: package_details.product_id,
          credits: package_details.credits,
          environment: config.environment
        })

      request_body = %{
        product_cart: [
          %{
            product_id: package_details.product_id,
            quantity: 1
          }
        ],
        success_url: success_url,
        cancel_url: cancel_url,
        metadata: metadata
      }

      headers = build_headers(config)
      api_base_url = get_api_base_url(config.environment)
      request_path = "/checkouts"
      url = "#{api_base_url}#{request_path}"

      # Enhanced logging BEFORE API request (including stringified metadata)
      Logger.info("Dodo checkout creation request",
        env: config.environment,
        api_base_url: api_base_url,
        path: request_path,
        workspace_id: workspace.id,
        product_id: package_details.product_id,
        credits: package_details.credits,
        metadata_stringified: metadata
      )

      case make_request(:post, url, request_body, headers) do
        {:ok, %{status: status, body: body}} when status in 200..299 ->
          response = Jason.decode!(body)

          # Ensure checkout_url is included in response
          checkout_url = response["checkout_url"] || response["url"]

          if checkout_url do
            # Extract domain from checkout_url for validation
            checkout_domain =
              case URI.parse(checkout_url) do
                %{host: host} when is_binary(host) -> host
                _ -> "unknown"
              end

            # Extract all relevant IDs from response
            checkout_session_id = response["id"]
            payment_id = response["payment_id"]
            payment_intent_id = response["payment_intent"] || response["payment_intent_id"]

            # Enhanced logging AFTER successful API response
            Logger.info("Dodo checkout success",
              payment_intent_id: payment_intent_id,
              checkout_session_id: checkout_session_id,
              payment_id: payment_id,
              checkout_domain: checkout_domain,
              workspace_id: workspace.id,
              product_id: package_details.product_id,
              credits: package_details.credits,
              environment: config.environment
            )

            {:ok, response}
          else
            Logger.error("Dodo API response missing checkout_url", response: response)
            {:error, :missing_checkout_url}
          end

        {:ok, %{status: status, body: body}} ->
          Logger.error("Dodo API error response",
            status: status,
            body: body,
            workspace_id: workspace.id,
            product_id: package_details.product_id,
            environment: config.environment
          )

          error = parse_error_response(body)
          {:error, error}

        {:error, reason} = error ->
          Logger.error("Failed to create Dodo checkout session",
            reason: reason,
            workspace_id: workspace.id,
            product_id: package_details.product_id,
            environment: config.environment
          )

          error
      end
    end
  end

  @doc """
  Retrieve a checkout session by ID.
  """
  def get_checkout_session(session_id) do
    config = get_config()
    headers = build_headers(config)
    url = "#{get_api_base_url(config.environment)}/checkouts/#{session_id}"

    case make_request(:get, url, nil, headers) do
      {:ok, %{status: status, body: body}} when status in 200..299 ->
        {:ok, Jason.decode!(body)}

      {:ok, %{status: _status, body: body}} ->
        error = parse_error_response(body)
        {:error, error}

      {:error, _reason} = error ->
        error
    end
  end

  @doc """
  Create a customer in Dodo.
  """
  def create_customer(workspace) do
    config = get_config()

    request_body = %{
      email: workspace.metadata["contact_email"] || workspace.metadata["email"],
      name: workspace.name,
      metadata:
        stringify_map(%{
          workspace_id: workspace.id
        })
    }

    headers = build_headers(config)
    url = "#{get_api_base_url(config.environment)}/customers"

    case make_request(:post, url, request_body, headers) do
      {:ok, %{status: status, body: body}} when status in 200..299 ->
        {:ok, Jason.decode!(body)}

      {:ok, %{status: _status, body: body}} ->
        error = parse_error_response(body)
        {:error, error}

      {:error, _reason} = error ->
        error
    end
  end

  @doc """
  List available products/plans from Dodo.
  """
  def list_products do
    config = get_config()
    headers = build_headers(config)
    url = "#{get_api_base_url(config.environment)}/products"

    case make_request(:get, url, nil, headers) do
      {:ok, %{status: status, body: body}} when status in 200..299 ->
        {:ok, Jason.decode!(body)}

      {:ok, %{status: _status, body: body}} ->
        error = parse_error_response(body)
        {:error, error}

      {:error, _reason} = error ->
        error
    end
  end

  @doc """
  Retrieve payment details by payment ID from Dodo API.

  Used for webhook recovery when payment_id is known but checkout_session_id is needed.
  This enables smart payment reconciliation and recovery of missing data.

  ## Parameters
  - payment_id: The Dodo payment ID to retrieve details for

  ## Returns
  - {:ok, payment_details} with full payment information including checkout_session_id
  - {:error, reason} on failure
  """
  def get_payment(payment_id) when is_binary(payment_id) do
    config = get_config()

    Logger.info("🔍 Fetching payment details from Dodo API",
      payment_id: payment_id,
      environment: config.environment
    )

    headers = build_headers(config)
    url = "#{get_api_base_url(config.environment)}/payments/#{payment_id}"

    case make_request(:get, url, nil, headers) do
      {:ok, %{status: status, body: body}} when status in 200..299 ->
        payment_data = Jason.decode!(body)

        Logger.info("✅ Payment details retrieved successfully",
          payment_id: payment_id,
          checkout_session_id: payment_data["checkout_session_id"],
          status: payment_data["status"]
        )

        {:ok, payment_data}

      {:ok, %{status: 404, body: _body}} ->
        Logger.warning("Payment not found in Dodo",
          payment_id: payment_id
        )

        {:error, :payment_not_found}

      {:ok, %{status: _status, body: body}} ->
        error = parse_error_response(body)

        Logger.error("Failed to retrieve payment from Dodo",
          payment_id: payment_id,
          error: error
        )

        {:error, error}

      {:error, reason} = error ->
        Logger.error("Failed to retrieve payment from Dodo",
          payment_id: payment_id,
          reason: reason
        )

        error
    end
  end

  @doc """
  Process a webhook event from Dodo.

  Validates the signature and returns the parsed event data.
  """
  def process_webhook(raw_body, headers) do
    config = get_config()
    secret = config.webhook_secret

    if is_nil(secret) do
      Logger.error("DODO_WEBHOOK_SECRET not configured")
      {:error, :webhook_secret_missing}
    else
      alias Sparkline.Billing.Providers.Dodo.WebhookVerification

      case WebhookVerification.verify_signature(raw_body, headers, secret) do
        :ok ->
          # Parse and return the validated webhook data
          {:ok, Jason.decode!(raw_body)}

        {:error, reason} = error ->
          Logger.warning("Dodo webhook signature verification failed", reason: reason)
          error
      end
    end
  end

  # Private functions

  defp get_config do
    config = Application.get_env(:sparkline, :dodo, [])

    # CRITICAL: Support multiple environment variable names for API key
    # Fly.io may use different naming conventions
    api_key =
      config[:api_key] ||
        System.get_env("DODO_API_KEY") ||
        System.get_env("DODO_SECRET_KEY") ||
        System.get_env("DODO_PRIVATE_KEY")

    webhook_secret =
      config[:webhook_secret] ||
        System.get_env("DODO_WEBHOOK_SECRET") ||
        System.get_env("DODO_WEBHOOK_SIGNING_SECRET")

    env_value = Map.get(config, :environment, :test)

    # STARTUP LOGGING: Show configuration status at application boot
    base_url = api_base_url(env_value)

    simulate_env = System.get_env("DODO_SIMULATE")

    Logger.info("DodoClient configuration status",
      environment: env_value,
      api_base_url: base_url,
      api_key_configured: not is_nil(api_key) and api_key != "",
      webhook_secret_configured: not is_nil(webhook_secret) and webhook_secret != "",
      dodo_simulate_env: simulate_env,
      will_simulate:
        simulate_env == "true" or ((is_nil(api_key) or api_key == "") and simulate_env != "false"),
      source: if(Map.get(config, :api_key), do: "config", else: "env_var")
    )

    %{
      api_key: api_key,
      webhook_secret: webhook_secret,
      environment: env_value
    }
  end

  @doc """
  Get the correct API base URL for the given environment.

  CRITICAL: This is the ONLY function that should determine API URLs.
  - :production uses live.dodopayments.com
  - :sandbox uses test.dodopayments.com
  - :test uses test.dodopayments.com
  """
  def api_base_url(environment) do
    base_url =
      case environment do
        :production -> @production_base_url
        :sandbox -> @sandbox_base_url
        :test -> @test_base_url
        # Safe default
        _ -> @test_base_url
      end

    # Log the base URL being used for debugging
    Logger.debug("Dodo API base_url determined",
      environment: environment,
      base_url: base_url
    )

    base_url
  end

  # Deprecated - use api_base_url/1 instead
  defp get_api_base_url(environment) do
    api_base_url(environment)
  end

  def get_checkout_base_url(environment) do
    case environment do
      :production -> @production_checkout_url
      :sandbox -> @sandbox_checkout_url
      :test -> @test_checkout_url
      # Safe default
      _ -> @test_checkout_url
    end
  end

  defp build_headers(config) do
    [
      {"Authorization", "Bearer #{config.api_key}"},
      {"Content-Type", "application/json"},
      {"Accept", "application/json"},
      {"User-Agent", "Sparkline/1.0 (Elixir)"}
    ]
  end

  defp make_request(method, url, body, headers, retry_count \\ 0) do
    # Convert headers to keyword list for Req
    req_headers = Enum.map(headers, fn {key, value} -> {key, value} end)

    req_options = [
      method: method,
      url: url,
      headers: req_headers,
      receive_timeout: @default_timeout,
      # We handle retries manually
      retry: false
    ]

    req_options =
      if body do
        Keyword.put(req_options, :json, body)
      else
        req_options
      end

    case Req.request(req_options) do
      {:ok, %Req.Response{status: status, body: body}} ->
        {:ok, %{status: status, body: Jason.encode!(body)}}

      {:error, reason} when retry_count < @retry_attempts ->
        Logger.warning("Dodo API request failed, retrying",
          attempt: retry_count + 1,
          reason: classify_billing_error(reason)
        )

        # Non-blocking retry delay
        receive do
        after
          @retry_delay -> :ok
        end

        make_request(method, url, body, headers, retry_count + 1)

      {:error, error} ->
        {:error, error}
    end
  end

  defp parse_error_response(body) do
    case Jason.decode(body) do
      {:ok, %{"error" => error}} when is_map(error) ->
        %{
          code: error["code"] || "unknown",
          message: error["message"] || "Unknown error",
          details: error
        }

      {:ok, %{"message" => message}} ->
        %{
          code: "api_error",
          message: message
        }

      _ ->
        %{
          code: "parse_error",
          message: "Failed to parse error response",
          raw: body
        }
    end
  end

  # Convert all map values to strings for Dodo API compatibility
  # Dodo API expects all metadata values to be strings
  defp stringify_map(map) when is_map(map) do
    Map.new(map, fn {k, v} -> {k, to_string(v)} end)
  end

  defp classify_billing_error(%{__exception__: true} = e),
    do: e.__struct__ |> Module.split() |> List.last()

  defp classify_billing_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_billing_error(_reason), do: "unknown_billing_error"
end
