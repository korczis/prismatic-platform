defmodule PrismaticWeb.Billing.StripeClientBehaviour do
  @moduledoc """
  Contract interface for Stripe API operations.

  Defines a minimal, swappable interface for Stripe integration:
  - Create checkout sessions
  - Verify webhook signatures
  - Retrieve customer information
  - Handle subscription management

  ## Implementation Strategy

  This behaviour allows multiple implementations:
  - **Production**: Real Stripe API client (`StripeClient`)
  - **Development**: Fake Stripe client for local testing (`FakeStripeClient`)
  - **Test**: Mock Stripe client for unit tests (`MockStripeClient`)

  ## Usage

  ```elixir
  # Configure implementation via application env
  config :prismatic_web, :stripe_client, PrismaticWeb.Billing.FakeStripeClient

  # Use in code
  stripe_client = Application.get_env(:prismatic_web, :stripe_client)
  {:ok, session} = stripe_client.create_checkout_session(params)
  ```

  ## Webhook Security

  All implementations must:
  - Verify webhook signatures using configured secret
  - Return `{:ok, event}` for valid webhooks
  - Return `{:error, :invalid_signature}` for invalid webhooks
  - Log all webhook attempts for audit

  ## Idempotence

  Webhook handlers must be idempotent:
  - Use `event.id` as idempotency key
  - Skip processing if event already handled
  - Store processed event IDs permanently
  """

  @type checkout_params :: %{
          customer_email: String.t(),
          success_url: String.t(),
          cancel_url: String.t(),
          line_items: [line_item()],
          metadata: map()
        }

  @type line_item :: %{
          price: String.t(),
          quantity: integer()
        }

  @type session :: %{
          id: String.t(),
          url: String.t(),
          customer: String.t() | nil,
          payment_status: String.t(),
          metadata: map()
        }

  @type webhook_event :: %{
          id: String.t(),
          type: String.t(),
          data: map(),
          created: integer()
        }

  @type customer :: %{
          id: String.t(),
          email: String.t(),
          metadata: map()
        }

  @doc """
  Creates a new checkout session for payment processing.

  ## Parameters
  - `params` - Checkout session parameters including customer email, URLs, and line items

  ## Returns
  - `{:ok, session}` - Session created successfully with checkout URL
  - `{:error, reason}` - Session creation failed

  ## Example

      params = %{
        customer_email: "user@example.com",
        success_url: "https://app.example.com/success",
        cancel_url: "https://app.example.com/cancel",
        line_items: [
          %{price: "price_abc123", quantity: 1}
        ],
        metadata: %{user_id: "123", plan: "pro"}
      }

      {:ok, session} = stripe_client.create_checkout_session(params)
      redirect_to(session.url)
  """
  @callback create_checkout_session(checkout_params()) ::
              {:ok, session()} | {:error, term()}

  @doc """
  Verifies a Stripe webhook signature and parses the event.

  ## Parameters
  - `payload` - Raw webhook payload (binary)
  - `signature` - Stripe-Signature header value
  - `secret` - Webhook signing secret

  ## Returns
  - `{:ok, event}` - Webhook verified and event parsed
  - `{:error, :invalid_signature}` - Signature verification failed
  - `{:error, reason}` - Other verification errors

  ## Security

  MUST verify signature before processing webhook:
  1. Extract timestamp from signature
  2. Compute HMAC-SHA256 of "timestamp.payload"
  3. Compare computed signature with provided signature
  4. Check timestamp is within tolerance (5 minutes)

  ## Example

      @spec handle_webhook(term(), term()) :: term()
      def handle_webhook(conn, _params) do
        payload = conn.assigns.raw_body
        signature = get_req_header(conn, "stripe-signature")
        secret = Application.get_env(:prismatic_web, :stripe_webhook_secret)

        case stripe_client.verify_webhook(payload, signature, secret) do
          {:ok, event} ->
            process_event(event)
            send_resp(conn, 200, "ok")

          {:error, :invalid_signature} ->
            send_resp(conn, 400, "invalid signature")
        end
      end
  """
  @callback verify_webhook(payload :: binary(), signature :: String.t(), secret :: String.t()) ::
              {:ok, webhook_event()} | {:error, term()}

  @doc """
  Retrieves customer information by customer ID.

  ## Parameters
  - `customer_id` - Stripe customer ID (cus_...)

  ## Returns
  - `{:ok, customer}` - Customer found
  - `{:error, :not_found}` - Customer does not exist
  - `{:error, reason}` - Retrieval failed

  ## Example

      {:ok, customer} = stripe_client.get_customer("cus_abc123")
      customer.email  # => "user@example.com"
  """
  @callback get_customer(customer_id :: String.t()) ::
              {:ok, customer()} | {:error, term()}

  @doc """
  Retrieves checkout session information by session ID.

  ## Parameters
  - `session_id` - Stripe session ID (cs_...)

  ## Returns
  - `{:ok, session}` - Session found with current status
  - `{:error, :not_found}` - Session does not exist
  - `{:error, reason}` - Retrieval failed

  ## Example

      # After redirect from Stripe
      {:ok, session} = stripe_client.get_session(session_id)

      case session.payment_status do
        "paid" -> complete_purchase(session)
        "unpaid" -> show_payment_error()
      end
  """
  @callback get_session(session_id :: String.t()) ::
              {:ok, session()} | {:error, term()}
end
