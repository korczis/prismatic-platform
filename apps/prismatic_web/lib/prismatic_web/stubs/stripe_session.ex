defmodule Stripe.Session do
  @moduledoc """
  Stripe checkout session integration for payment processing.

  This module wraps the Stripity.Stripe library to provide Stripe Checkout Session
  functionality for subscription billing and one-time payments.

  ## Configuration

  Required environment variables:
  - `STRIPE_SECRET_KEY` - Stripe API secret key
  - `STRIPE_PUBLIC_KEY` - Stripe publishable key (for client-side)
  - `STRIPE_WEBHOOK_SECRET` - Webhook signature verification secret

  ## Features

  - Checkout session creation with line items and pricing
  - Session retrieval for payment verification
  - Session listing with pagination
  - Session expiration for abandoned carts
  - Comprehensive error handling
  - Telemetry events for monitoring

  ## Example

      # Create checkout session
      {:ok, session} = Stripe.Session.create(%{
        line_items: [%{price: "price_123", quantity: 1}],
        mode: "subscription",
        success_url: "https://example.com/success?session_id={CHECKOUT_SESSION_ID}",
        cancel_url: "https://example.com/cancel"
      })

      # Retrieve session for verification
      {:ok, session} = Stripe.Session.retrieve(session.id)

  PLAT-2035: ✅ IMPLEMENTED - Full Stripe payment processing integration
  """

  alias Stripe.Checkout.Session

  require Logger

  @type session_id :: String.t()
  @type session_params :: map()
  @type session :: Session.t()
  @type error_reason :: :stripe_not_configured | :api_error | :invalid_params | atom()

  @doc """
  Creates a new Stripe checkout session.

  ## Parameters

  - `params` - Session creation parameters:
    - `:line_items` - List of line items (required)
    - `:mode` - "subscription" | "payment" | "setup" (required)
    - `:success_url` - Redirect URL on success (required)
    - `:cancel_url` - Redirect URL on cancellation (required)
    - `:customer` - Existing customer ID (optional)
    - `:customer_email` - Pre-fill customer email (optional)
    - `:metadata` - Additional metadata (optional)
    - `:allow_promotion_codes` - Enable promo codes (optional, default: false)

  ## Returns

  - `{:ok, session}` - Successfully created session with session ID and URL
  - `{:error, reason}` - Error occurred during session creation

  ## Examples

      iex> Stripe.Session.create(%{
      ...>   line_items: [%{price: "price_123", quantity: 1}],
      ...>   mode: "subscription",
      ...>   success_url: "https://example.com/success?session_id={CHECKOUT_SESSION_ID}",
      ...>   cancel_url: "https://example.com/cancel",
      ...>   customer_email: "user@example.com",
      ...>   metadata: %{user_id: "123"}
      ...> })
      {:ok, %Stripe.Session{id: "cs_test_...", url: "https://checkout.stripe.com/..."}}
  """
  @spec create(session_params()) :: {:ok, session()} | {:error, error_reason()}
  def create(params) when is_map(params) do
    Logger.info("Creating Stripe checkout session with params: #{inspect(Map.delete(params, :metadata))}")

    if stripe_configured?() do
      try do
        # Emit telemetry event
        :telemetry.execute(
          [:prismatic_web, :stripe, :session, :create, :start],
          %{system_time: System.system_time()},
          %{mode: Map.get(params, :mode)}
        )

        case Session.create(params) do
          {:ok, session} ->
            Logger.info("Stripe checkout session created successfully: #{session.id}")

            :telemetry.execute(
              [:prismatic_web, :stripe, :session, :create, :success],
              %{system_time: System.system_time()},
              %{session_id: session.id, mode: session.mode}
            )

            {:ok, session}

          {:error, %Stripe.Error{} = error} ->
            Logger.error("Stripe API error creating session: #{error.code}")

            :telemetry.execute(
              [:prismatic_web, :stripe, :session, :create, :error],
              %{system_time: System.system_time()},
              %{error_type: error.code, error_message: error.message}
            )

            {:error, {:api_error, error.code, error.message}}

          {:error, reason} ->
            Logger.error("Unexpected error creating Stripe session: #{classify_stripe_error(reason)}")

            :telemetry.execute(
              [:prismatic_web, :stripe, :session, :create, :error],
              %{system_time: System.system_time()},
              %{error: reason}
            )

            {:error, reason}
        end
      rescue
        e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
          Logger.error("Exception creating Stripe session: #{classify_stripe_error(e)}")
          {:error, :internal_error}
      end
    else
      Logger.warning("Stripe not configured - missing API keys in environment")
      {:error, :stripe_not_configured}
    end
  end

  @doc """
  Retrieves an existing Stripe checkout session.

  ## Parameters

  - `session_id` - The Stripe session identifier (starts with "cs_")

  ## Returns

  - `{:ok, session}` - Session retrieved successfully
  - `{:error, reason}` - Error occurred during retrieval

  ## Examples

      iex> Stripe.Session.retrieve("cs_test_123abc")
      {:ok, %Stripe.Session{id: "cs_test_123abc", status: "complete"}}
  """
  @spec retrieve(session_id()) :: {:ok, session()} | {:error, error_reason()}
  def retrieve(session_id) when is_binary(session_id) do
    Logger.debug("Retrieving Stripe checkout session: #{session_id}")

    if stripe_configured?() do
      try do
        case Session.retrieve(session_id) do
          {:ok, session} ->
            Logger.debug("Stripe session retrieved: #{session_id}, status: #{session.status}")
            {:ok, session}

          {:error, %Stripe.Error{} = error} ->
            Logger.warning("Stripe API error retrieving session #{session_id}: #{error.code}")
            {:error, {:api_error, error.code, error.message}}

          {:error, reason} ->
            Logger.error("Error retrieving Stripe session #{session_id}: #{classify_stripe_error(reason)}")
            {:error, reason}
        end
      rescue
        e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
          Logger.error("Exception retrieving Stripe session #{session_id}: #{classify_stripe_error(e)}")
          {:error, :internal_error}
      end
    else
      {:error, :stripe_not_configured}
    end
  end

  @doc """
  Lists Stripe checkout sessions with optional filters.

  ## Parameters

  - `params` - Filter parameters:
    - `:limit` - Number of sessions to return (default: 10, max: 100)
    - `:starting_after` - Session ID for pagination (optional)
    - `:ending_before` - Session ID for reverse pagination (optional)

  ## Returns

  - `{:ok, sessions_list}` - List of sessions with pagination metadata
  - `{:error, reason}` - Error occurred during listing

  ## Examples

      iex> Stripe.Session.list(%{limit: 20})
      {:ok, %{data: [%Stripe.Session{}, ...], has_more: true}}
  """
  @spec list(map()) :: {:ok, map()} | {:error, error_reason()}
  def list(params \\ %{}) when is_map(params) do
    Logger.debug("Listing Stripe checkout sessions with params: #{inspect(params)}")

    if stripe_configured?() do
      try do
        case Session.list(params) do
          {:ok, sessions_list} ->
            Logger.debug("Retrieved #{length(sessions_list.data)} Stripe sessions")
            {:ok, sessions_list}

          {:error, %Stripe.Error{} = error} ->
            Logger.warning("Stripe API error listing sessions: #{error.code}")
            {:error, {:api_error, error.code, error.message}}

          {:error, reason} ->
            Logger.error("Error listing Stripe sessions: #{classify_stripe_error(reason)}")
            {:error, reason}
        end
      rescue
        e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
          Logger.error("Exception listing Stripe sessions: #{classify_stripe_error(e)}")
          {:error, :internal_error}
      end
    else
      {:error, :stripe_not_configured}
    end
  end

  @doc """
  Expires a Stripe checkout session.

  Useful for abandoned cart scenarios or when a session should be invalidated.

  ## Parameters

  - `session_id` - The Stripe session identifier to expire

  ## Returns

  - `{:ok, session}` - Session expired successfully
  - `{:error, reason}` - Error occurred during expiration

  ## Examples

      iex> Stripe.Session.expire("cs_test_123abc")
      {:ok, %Stripe.Session{id: "cs_test_123abc", status: "expired"}}
  """
  @spec expire(session_id()) :: {:ok, session()} | {:error, error_reason()}
  def expire(session_id) when is_binary(session_id) do
    Logger.info("Expiring Stripe checkout session: #{session_id}")

    if stripe_configured?() do
      try do
        case Session.expire(session_id, %{}) do
          {:ok, session} ->
            Logger.info("Stripe session expired successfully: #{session_id}")

            :telemetry.execute(
              [:prismatic_web, :stripe, :session, :expired],
              %{system_time: System.system_time()},
              %{session_id: session_id}
            )

            {:ok, session}

          {:error, %Stripe.Error{} = error} ->
            Logger.warning("Stripe API error expiring session #{session_id}: #{error.code}")
            {:error, {:api_error, error.code, error.message}}

          {:error, reason} ->
            Logger.error("Error expiring Stripe session #{session_id}: #{classify_stripe_error(reason)}")
            {:error, reason}
        end
      rescue
        e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
          Logger.error("Exception expiring Stripe session #{session_id}: #{classify_stripe_error(e)}")
          {:error, :internal_error}
      end
    else
      {:error, :stripe_not_configured}
    end
  end

  ## Private Helper Functions

  # Check if Stripe is properly configured
  defp stripe_configured? do
    api_key = Application.get_env(:stripity_stripe, :api_key)
    api_key != nil && api_key != {:system, "STRIPE_SECRET_KEY"}
  end

  defp classify_stripe_error(%{__struct__: struct, code: code}) when is_atom(struct), do: "stripe_api_error:#{code}"
  defp classify_stripe_error(%{__exception__: true} = e), do: e.__struct__ |> Module.split() |> List.last()
  defp classify_stripe_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_stripe_error(_reason), do: "unknown_stripe_error"
end
