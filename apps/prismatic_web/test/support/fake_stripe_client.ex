if Mix.env() in [:test, :dev] do
  defmodule PrismaticWeb.Billing.FakeStripeClient do
    @moduledoc """
    Fake Stripe client for development and testing.

    **CRITICAL SECURITY NOTICE**: This module contains fake implementations and should
    NEVER be used in production. Compile-time guards ensure it's only available in
    :test and :dev environments.

    Simulates Stripe API behavior without making real API calls:
    - Generates fake session IDs and checkout URLs
    - Simulates webhook events with valid structure
    - Returns deterministic responses for testing
    - Logs all operations for debugging

    ## Environment Restrictions

    This module is ONLY compiled in `:test` and `:dev` environments. Production builds
    will exclude this entirely to prevent accidental usage.

    ## Configuration

    ```elixir
    # config/dev.exs
    config :prismatic_web, :stripe_client, PrismaticWeb.Billing.FakeStripeClient

    # config/test.exs
    config :prismatic_web, :stripe_client, PrismaticWeb.Billing.FakeStripeClient
    ```

    ## Fake Data Generation

    - Session IDs: `cs_test_<random>`
    - Customer IDs: `cus_fake_<random>`
    - Checkout URLs: `http://localhost:4000/fake-stripe/checkout/<session_id>`
    - Webhook events: Valid structure with fake data

    ## Webhook Simulation

    Use `simulate_webhook_event/2` to trigger webhook events in tests:

    ```elixir
    event = FakeStripeClient.simulate_webhook_event("checkout.session.completed", %{
      session_id: "cs_test_123",
      customer_email: "test@example.com"
    })

    # Send event to webhook handler
    post(conn, "/webhooks/stripe", Jason.encode!(event))
    ```
    """

    @behaviour PrismaticWeb.Billing.StripeClientBehaviour

    require Logger

    @impl true
    @spec create_checkout_session(term()) :: {:ok, term()} | {:error, term()}
    def create_checkout_session(params) do
      session_id = generate_session_id()
      customer_id = generate_customer_id()

      Logger.info("[FakeStripeClient] Creating checkout session",
        session_id: session_id,
        customer_email: params.customer_email,
        line_items: length(params.line_items)
      )

      session = %{
        id: session_id,
        url: "http://localhost:4000/fake-stripe/checkout/#{session_id}",
        customer: customer_id,
        payment_status: "unpaid",
        metadata: params.metadata,
        customer_email: params.customer_email,
        success_url: params.success_url,
        cancel_url: params.cancel_url,
        line_items: params.line_items,
        created: System.system_time(:second)
      }

      # Store session in ETS for later retrieval
      :ets.insert(:fake_stripe_sessions, {session_id, session})

      {:ok, session}
    end

    @impl true
    @spec verify_webhook(term(), term(), term()) :: term()
    def verify_webhook(payload, signature, secret) do
      Logger.debug("[FakeStripeClient] Verifying webhook",
        payload_size: byte_size(payload),
        signature_present: signature != nil,
        secret_configured: secret != nil
      )

      # In fake mode, always verify successfully if signature matches expected format
      case parse_signature(signature) do
        {:ok, timestamp, _sig} ->
          # Check timestamp is recent (within 5 minutes)
          current_time = System.system_time(:second)
          age = current_time - timestamp

          cond do
            age > 300 ->
              Logger.warning("[FakeStripeClient] Webhook timestamp too old", age: age)
              {:error, :timestamp_too_old}

            age < -60 ->
              Logger.warning("[FakeStripeClient] Webhook timestamp in future", age: age)
              {:error, :timestamp_in_future}

            true ->
              # Parse event from payload
              case Jason.decode(payload) do
                {:ok, event} ->
                  Logger.info("[FakeStripeClient] Webhook verified",
                    event_type: event["type"],
                    event_id: event["id"]
                  )

                  {:ok, normalize_event(event)}

                {:error, reason} ->
                  Logger.error("[FakeStripeClient] Invalid JSON payload", error: reason)
                  {:error, :invalid_json}
              end
          end

        {:error, :invalid_signature_format} ->
          Logger.warning("[FakeStripeClient] Invalid signature format")
          {:error, :invalid_signature}
      end
    end

    @impl true
    @spec get_customer(term()) :: {:ok, term()} | {:error, term()}
    def get_customer(customer_id) do
      Logger.debug("[FakeStripeClient] Getting customer", customer_id: customer_id)

      # Return fake customer data
      customer = %{
        id: customer_id,
        email: "fake_customer_#{String.slice(customer_id, -8..-1)}@example.com",
        metadata: %{},
        # Created yesterday
        created: System.system_time(:second) - 86_400
      }

      {:ok, customer}
    end

    @impl true
    @spec get_session(term()) :: {:ok, term()} | {:error, term()}
    def get_session(session_id) do
      Logger.debug("[FakeStripeClient] Getting session", session_id: session_id)

      # Try to retrieve from ETS first
      case :ets.lookup(:fake_stripe_sessions, session_id) do
        [{^session_id, session}] ->
          {:ok, session}

        [] ->
          # Return fake session if not found in ETS
          customer_id = generate_customer_id()

          session = %{
            id: session_id,
            url: "http://localhost:4000/fake-stripe/checkout/#{session_id}",
            customer: customer_id,
            # Assume paid if retrieved after checkout
            payment_status: "paid",
            metadata: %{},
            customer_email: "fake@example.com",
            # Created 5 minutes ago
            created: System.system_time(:second) - 300
          }

          {:ok, session}
      end
    end

    # Public API for testing

    @doc """
    Simulates a Stripe webhook event for testing.

    Returns a properly formatted webhook event that can be sent to the webhook handler.
    """
    @spec simulate_webhook_event(term(), term()) :: term()
    def simulate_webhook_event(event_type, data \\ %{}) do
      event_id = "evt_fake_#{:rand.uniform(999_999_999)}"
      timestamp = System.system_time(:second)

      event = %{
        "id" => event_id,
        "type" => event_type,
        "created" => timestamp,
        "data" => %{
          "object" =>
            Map.merge(
              %{
                "id" => Map.get(data, :session_id) || generate_session_id(),
                "customer" => Map.get(data, :customer_id) || generate_customer_id(),
                "customer_email" => Map.get(data, :customer_email) || "test@example.com",
                "payment_status" => Map.get(data, :payment_status) || "paid",
                "metadata" => Map.get(data, :metadata, %{})
              },
              data
            )
        }
      }

      Logger.info("[FakeStripeClient] Simulated webhook event",
        event_type: event_type,
        event_id: event_id
      )

      event
    end

    @doc """
    Generates a valid fake webhook signature for testing.

    Use this to sign webhook payloads in tests.
    """
    @spec generate_webhook_signature(term(), term()) :: term()
    def generate_webhook_signature(payload, secret) when is_binary(payload) and is_binary(secret) do
      timestamp = System.system_time(:second)
      signed_payload = "#{timestamp}.#{payload}"
      signature = :hmac |> :crypto.mac(:sha256, secret, signed_payload) |> Base.encode16(case: :lower)

      "t=#{timestamp},v1=#{signature}"
    end

    @doc """
    Initializes fake Stripe ETS table for session storage.

    Should be called during application startup in dev/test modes.
    """
    @spec init_storage() :: term()
    def init_storage do
      case :ets.whereis(:fake_stripe_sessions) do
        :undefined ->
          :ets.new(:fake_stripe_sessions, [:set, :public, :named_table])
          Logger.info("[FakeStripeClient] Initialized session storage")
          :ok

        _table ->
          :ok
      end
    end

    @doc """
    Clears all stored fake Stripe sessions.

    Useful for test cleanup.
    """
    @spec clear_storage() :: term()
    def clear_storage do
      case :ets.whereis(:fake_stripe_sessions) do
        :undefined ->
          :ok

        _table ->
          :ets.delete_all_objects(:fake_stripe_sessions)
          Logger.debug("[FakeStripeClient] Cleared session storage")
          :ok
      end
    end

    # Private functions

    defp generate_session_id do
      "cs_test_#{:rand.uniform(999_999_999_999_999_999)}"
    end

    defp generate_customer_id do
      "cus_fake_#{:rand.uniform(999_999_999_999_999_999)}"
    end

    defp parse_signature(nil), do: {:error, :invalid_signature_format}
    defp parse_signature(""), do: {:error, :invalid_signature_format}

    defp parse_signature(signature) do
      # Parse Stripe signature format: "t=<timestamp>,v1=<signature>"
      parts = String.split(signature, ",")

      timestamp =
        parts
        |> Enum.find(&String.starts_with?(&1, "t="))
        |> case do
          "t=" <> ts -> String.to_integer(ts)
          nil -> nil
        end

      sig =
        parts
        |> Enum.find(&String.starts_with?(&1, "v1="))
        |> case do
          "v1=" <> s -> s
          nil -> nil
        end

      case {timestamp, sig} do
        {nil, _} -> {:error, :invalid_signature_format}
        {_, nil} -> {:error, :invalid_signature_format}
        {ts, s} -> {:ok, ts, s}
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
  end
end
