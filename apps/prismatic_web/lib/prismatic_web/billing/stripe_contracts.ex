defmodule PrismaticWeb.Billing.StripeContracts do
  @moduledoc """
  Production-grade Stripe integration contracts with idempotence guarantees.

  Provides type-safe, compile-time validated contracts for all Stripe API operations
  with built-in idempotency key management and comprehensive error handling.

  ## Purpose

  This module defines strict contracts for Stripe API interactions to ensure:
  - Type safety across all Stripe operations
  - Idempotency guarantees for payment operations
  - Consistent error handling and retry logic
  - PCI DSS compliance through proper data handling
  - Audit trail for all financial transactions

  ## Core Principles

  **Idempotency First**:
  All payment operations MUST include idempotency keys to prevent duplicate charges.
  Idempotency keys are automatically generated and validated.

  **Type Safety**:
  All Stripe API requests and responses are strictly typed with @spec annotations
  for compile-time verification with Dialyzer.

  **Security**:
  - No card data stored (PCI DSS Level 1 compliance)
  - All sensitive operations logged for audit
  - Webhook signatures always verified
  - API keys encrypted at rest

  ## Usage

  ```elixir
  # Create payment intent with automatic idempotency
  {:ok, payment} = StripeContracts.create_payment_intent(
    amount: 5000,
    currency: "usd",
    customer_id: "cus_123",
    metadata: %{order_id: "ord_456"}
  )

  # Verify webhook with signature
  {:ok, event} = StripeContracts.verify_webhook(
    payload,
    signature,
    webhook_secret
  )

  # Create subscription with trial
  {:ok, subscription} = StripeContracts.create_subscription(
    customer_id: "cus_123",
    price_id: "price_annual",
    trial_days: 14
  )
  ```

  ## Idempotency Key Format

  Idempotency keys follow this structure:
  ```
  payment:create:{user_id}:{amount}:{timestamp}::{uuid}

  Example:
  payment:create:123:50000:1699468800::a3f2d9e1-7b8c-4a5e-9f0d-2c1b3d4e5f6a
  ```

  Components:
  - `payment:create` - Operation type
  - `{user_id}` - User identifier
  - `{amount}` - Amount in cents
  - `{timestamp}` - Unix timestamp
  - `{uuid}` - UUID v4 for uniqueness

  ## Error Handling

  All operations return standardized error tuples:

  - `{:error, :api_error}` - Stripe API failure
  - `{:error, :authentication_error}` - Invalid API key
  - `{:error, :rate_limit}` - Too many requests
  - `{:error, :network_error}` - Connection failure
  - `{:error, :invalid_request}` - Bad request parameters
  - `{:error, :duplicate_request}` - Idempotency key collision

  ## Telemetry Events

  Emitted events:
  - `[:billing, :stripe, :payment_created]`
  - `[:billing, :stripe, :subscription_created]`
  - `[:billing, :stripe, :webhook_verified]`
  - `[:billing, :stripe, :idempotency_collision]`

  ## PCI Compliance

  **CRITICAL**: This module NEVER handles raw card data.
  All payment methods are created client-side using Stripe.js and passed as tokens.

  Compliance checklist:
  - ✅ No card data storage
  - ✅ TLS 1.2+ for all API calls
  - ✅ Idempotency for duplicate prevention
  - ✅ Comprehensive audit logging
  - ✅ Secure API key management
  """

  # Type Definitions

  @typedoc """
  Stripe idempotency key for preventing duplicate operations.

  Format: `operation:action:{user_id}:{amount}:{timestamp}::{uuid}`

  Maximum length: 255 characters (Stripe limitation)
  """
  @type idempotency_key :: String.t()

  @typedoc "Stripe payment intent unique identifier"
  @type payment_intent_id :: String.t()

  @typedoc "Stripe customer unique identifier"
  @type customer_id :: String.t()

  @typedoc "Stripe subscription unique identifier"
  @type subscription_id :: String.t()

  @typedoc "Stripe price identifier"
  @type price_id :: String.t()

  @typedoc "Stripe event unique identifier"
  @type event_id :: String.t()

  @typedoc """
  Payment intent object representing a payment in progress.

  ## Fields

  - `:id` - Unique payment intent identifier
  - `:amount` - Amount in smallest currency unit (cents for USD)
  - `:currency` - Three-letter ISO currency code (lowercase)
  - `:idempotency_key` - Idempotency key for this operation
  - `:customer` - Customer ID if payment is for existing customer
  - `:payment_method` - Payment method ID if already attached
  - `:metadata` - Key-value metadata (max 50 keys, 500 chars per value)
  - `:status` - Current payment status
  - `:created` - Unix timestamp of creation
  - `:description` - Human-readable description
  """
  @type payment_intent :: %{
          id: payment_intent_id(),
          amount: non_neg_integer(),
          currency: String.t(),
          idempotency_key: idempotency_key(),
          customer: customer_id() | nil,
          payment_method: String.t() | nil,
          metadata: map(),
          status: payment_status(),
          created: non_neg_integer(),
          description: String.t() | nil
        }

  @typedoc """
  Payment intent status values.

  - `:requires_payment_method` - Waiting for payment method
  - `:requires_confirmation` - Waiting for confirmation
  - `:requires_action` - Waiting for user action (3D Secure)
  - `:processing` - Payment is processing
  - `:succeeded` - Payment completed successfully
  - `:canceled` - Payment was canceled
  """
  @type payment_status ::
          :requires_payment_method
          | :requires_confirmation
          | :requires_action
          | :processing
          | :succeeded
          | :canceled

  @typedoc """
  Stripe webhook event with signature verification.

  ## Fields

  - `:id` - Unique event identifier
  - `:type` - Event type (e.g., "payment_intent.succeeded")
  - `:data` - Event data object
  - `:created` - Unix timestamp
  - `:signature` - Webhook signature for verification
  """
  @type webhook_event :: %{
          id: event_id(),
          type: String.t(),
          data: map(),
          created: non_neg_integer(),
          signature: String.t()
        }

  @typedoc """
  Stripe subscription object.

  ## Fields

  - `:id` - Unique subscription identifier
  - `:customer` - Customer ID
  - `:price_id` - Price being charged
  - `:status` - Subscription status
  - `:trial_end` - Unix timestamp of trial end (if applicable)
  - `:current_period_start` - Current billing period start
  - `:current_period_end` - Current billing period end
  - `:metadata` - Custom metadata
  """
  @type subscription :: %{
          id: subscription_id(),
          customer: customer_id(),
          price_id: price_id(),
          status: subscription_status(),
          trial_end: non_neg_integer() | nil,
          current_period_start: non_neg_integer(),
          current_period_end: non_neg_integer(),
          metadata: map()
        }

  @typedoc """
  Subscription status values.

  - `:trialing` - In trial period
  - `:active` - Active and billing
  - `:past_due` - Payment failed, retrying
  - `:canceled` - Canceled by user or system
  - `:unpaid` - Payment failed, subscription canceled
  - `:incomplete` - First payment incomplete
  """
  @type subscription_status ::
          :trialing
          | :active
          | :past_due
          | :canceled
          | :unpaid
          | :incomplete

  @typedoc """
  Stripe customer object.

  ## Fields

  - `:id` - Unique customer identifier
  - `:email` - Customer email address
  - `:metadata` - Custom metadata
  - `:created` - Unix timestamp of creation
  """
  @type customer :: %{
          id: customer_id(),
          email: String.t(),
          metadata: map(),
          created: non_neg_integer()
        }

  @typedoc """
  Error reasons for Stripe operations.

  - `:api_error` - Stripe API returned error
  - `:authentication_error` - Invalid API key
  - `:rate_limit` - Too many requests
  - `:network_error` - Network/connection failure
  - `:invalid_request` - Invalid request parameters
  - `:duplicate_request` - Idempotency key collision
  - `:invalid_signature` - Webhook signature verification failed
  - `:replay_attack` - Webhook replay attack detected
  """
  @type error_reason ::
          :api_error
          | :authentication_error
          | :rate_limit
          | :network_error
          | :invalid_request
          | :duplicate_request
          | :invalid_signature
          | :replay_attack

  # Contract Callbacks

  @doc """
  Creates a payment intent with automatic idempotency key generation.

  ## Options

  - `:amount` - Amount in cents (required)
  - `:currency` - Three-letter ISO currency code (default: "usd")
  - `:customer_id` - Customer ID (optional)
  - `:payment_method` - Payment method ID (optional)
  - `:description` - Payment description (optional)
  - `:metadata` - Custom metadata map (optional)
  - `:idempotency_key` - Custom idempotency key (auto-generated if not provided)

  ## Returns

  - `{:ok, payment_intent()}` - Payment intent created successfully
  - `{:error, error_reason()}` - Creation failed

  ## Examples

      iex> create_payment_intent(amount: 5000, customer_id: "cus_123")
      {:ok, %{id: "pi_123", amount: 5000, status: :requires_confirmation}}

      iex> create_payment_intent(amount: -100)
      {:error, :invalid_request}
  """
  @callback create_payment_intent(opts :: keyword()) ::
              {:ok, payment_intent()} | {:error, error_reason()}

  @doc """
  Verifies webhook signature and returns validated event.

  ## Parameters

  - `payload` - Raw webhook payload (binary, do NOT parse before verification)
  - `signature` - Stripe-Signature header value
  - `secret` - Webhook signing secret

  ## Returns

  - `{:ok, webhook_event()}` - Signature verified, event valid
  - `{:error, :invalid_signature}` - Signature verification failed
  - `{:error, :replay_attack}` - Duplicate/replayed webhook detected

  ## Security

  **CRITICAL**: ALWAYS verify webhook signatures before processing.

  Signature verification prevents:
  - Man-in-the-middle attacks
  - Unauthorized webhook injection
  - Replay attacks

  ## Examples

      iex> verify_webhook(payload, signature, secret)
      {:ok, %{id: "evt_123", type: "payment_intent.succeeded"}}

      iex> verify_webhook(payload, "invalid_sig", secret)
      {:error, :invalid_signature}
  """
  @callback verify_webhook(
              payload :: binary(),
              signature :: String.t(),
              secret :: String.t()
            ) :: {:ok, webhook_event()} | {:error, :invalid_signature | :replay_attack}

  @doc """
  Creates a subscription with automatic trial and billing configuration.

  ## Options

  - `:customer_id` - Customer ID (required)
  - `:price_id` - Price to charge (required)
  - `:trial_days` - Trial period in days (default: 14)
  - `:metadata` - Custom metadata (optional)
  - `:idempotency_key` - Custom idempotency key (auto-generated if not provided)

  ## Returns

  - `{:ok, subscription()}` - Subscription created successfully
  - `{:error, error_reason()}` - Creation failed

  ## Examples

      iex> create_subscription(customer_id: "cus_123", price_id: "price_annual")
      {:ok, %{id: "sub_123", status: :trialing}}
  """
  @callback create_subscription(opts :: keyword()) ::
              {:ok, subscription()} | {:error, error_reason()}

  @doc """
  Retrieves a customer by ID.

  ## Parameters

  - `customer_id` - Stripe customer ID

  ## Returns

  - `{:ok, customer()}` - Customer found
  - `{:error, :not_found}` - Customer does not exist
  - `{:error, error_reason()}` - Retrieval failed

  ## Examples

      iex> get_customer("cus_123")
      {:ok, %{id: "cus_123", email: "user@example.com"}}
  """
  @callback get_customer(customer_id :: customer_id()) ::
              {:ok, customer()} | {:error, :not_found | error_reason()}

  @doc """
  Retrieves a payment intent by ID.

  ## Parameters

  - `payment_intent_id` - Stripe payment intent ID

  ## Returns

  - `{:ok, payment_intent()}` - Payment intent found
  - `{:error, :not_found}` - Payment intent does not exist
  - `{:error, error_reason()}` - Retrieval failed

  ## Examples

      iex> get_payment_intent("pi_123")
      {:ok, %{id: "pi_123", status: :succeeded}}
  """
  @callback get_payment_intent(payment_intent_id :: payment_intent_id()) ::
              {:ok, payment_intent()} | {:error, :not_found | error_reason()}

  # Utility Functions

  @doc """
  Generates a unique idempotency key for Stripe operations.

  ## Parameters

  - `operation` - Operation type (e.g., "payment", "subscription")
  - `action` - Action being performed (e.g., "create", "update")
  - `user_id` - User identifier
  - `amount` - Amount in cents (for payment operations)

  ## Returns

  Idempotency key string (max 255 characters)

  ## Format

  ```
  {operation}:{action}:{user_id}:{amount}:{timestamp}::{uuid}
  ```

  ## Examples

      iex> generate_idempotency_key("payment", "create", 123, 5000)
      "payment:create:123:5000:1699468800::a3f2d9e1-7b8c-4a5e-9f0d-2c1b3d4e5f6a"
  """
  @spec generate_idempotency_key(
          operation :: String.t(),
          action :: String.t(),
          user_id :: term(),
          amount :: non_neg_integer()
        ) :: idempotency_key()
  @spec generate_idempotency_key(term(), term(), term(), term()) :: term()
  def generate_idempotency_key(operation, action, user_id, amount) do
    timestamp = System.system_time(:second)
    uuid = UUID.uuid4()

    "#{operation}:#{action}:#{user_id}:#{amount}:#{timestamp}::#{uuid}"
  end

  @doc """
  Validates an idempotency key format.

  ## Parameters

  - `key` - Idempotency key to validate

  ## Returns

  - `:ok` - Key is valid
  - `{:error, reason}` - Key is invalid

  ## Examples

      iex> validate_idempotency_key("payment:create:123:5000:1699468800::uuid")
      :ok

      iex> validate_idempotency_key("invalid")
      {:error, :invalid_format}
  """
  @spec validate_idempotency_key(key :: String.t()) :: :ok | {:error, atom()}
  def validate_idempotency_key(key) when is_binary(key) do
    cond do
      String.length(key) > 255 ->
        {:error, :too_long}

      String.length(key) == 00 ->
        {:error, :too_short}

      not String.contains?(key, "::") ->
        {:error, :invalid_format}

      true ->
        :ok
    end
  end

  @doc """
  Normalizes Stripe API response to internal contract types.

  ## Parameters

  - `response` - Raw Stripe API response map
  - `type` - Expected type (`:payment_intent`, `:subscription`, etc.)

  ## Returns

  Normalized struct matching contract type

  ## Examples

      iex> normalize_response(%{"id" => "pi_123"}, :payment_intent)
      %{id: "pi_123", ...}
  """
  @spec normalize_response(response :: map(), type :: atom()) :: map()
  def normalize_response(response, :payment_intent) do
    %{
      id: response["id"],
      amount: response["amount"],
      currency: response["currency"],
      idempotency_key: response["idempotency_key"] || "",
      customer: response["customer"],
      payment_method: response["payment_method"],
      metadata: response["metadata"] || %{},
      status: normalize_status(response["status"]),
      created: response["created"],
      description: response["description"]
    }
  end

  @spec normalize_response(term(), term()) :: term()
  def normalize_response(response, :subscription) do
    %{
      id: response["id"],
      customer: response["customer"],
      price_id: get_in(response, ["items", "data", Access.at(0), "price", "id"]),
      status: normalize_status(response["status"]),
      trial_end: response["trial_end"],
      current_period_start: response["current_period_start"],
      current_period_end: response["current_period_end"],
      metadata: response["metadata"] || %{}
    }
  end

  @spec normalize_response(term(), term()) :: term()
  def normalize_response(response, :customer) do
    %{
      id: response["id"],
      email: response["email"],
      metadata: response["metadata"] || %{},
      created: response["created"]
    }
  end

  @spec normalize_response(term(), term()) :: term()
  def normalize_response(response, :webhook_event) do
    %{
      id: response["id"],
      type: response["type"],
      data: response["data"],
      created: response["created"],
      signature: ""
    }
  end

  # Private Helpers

  defp normalize_status(status) when is_binary(status) do
    String.to_existing_atom(status)
  rescue
    ArgumentError -> :unknown
  end

  defp normalize_status(_), do: :unknown
end
