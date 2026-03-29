defmodule Hawkeye.Billing.DodoProvider do
  @moduledoc """
  Dodo Payments provider implementation conforming to Hawkeye.Billing.Provider behaviour.

  Implements the standardized billing provider interface for Dodo Payments,
  handling checkout creation, webhook verification, and event transformation.
  """

  @behaviour Hawkeye.Billing.Provider

  alias Hawkeye.Billing.DodoClient

  require Logger

  @doc """
  Creates a checkout session with Dodo Payments.

  Transforms standard checkout parameters to Dodo-specific format
  and returns standardized checkout result.

  ## Parameters
  - params: Standard checkout parameters (see Provider behaviour)

  ## Returns
  - {:ok, Provider.checkout_result()} - Standardized checkout response
  - {:error, term()} - Error details
  """
  @impl true
  def create_checkout(params) do
    Logger.info("[DodoProvider] Creating checkout session",
      user_id: params.user_id,
      workspace_id: params.workspace_id
    )

    # Transform standard params to Dodo format
    dodo_params = %{
      user_id: params.user_id,
      workspace_id: params.workspace_id,
      price_id: params.price_id,
      customer_email: params.customer_email,
      success_url: params.success_url,
      cancel_url: params.cancel_url,
      metadata: params.metadata || %{}
    }

    case DodoClient.create_checkout(dodo_params) do
      {:ok, dodo_response} ->
        # Transform Dodo response to standardized format
        standardized_response = %{
          provider: :dodo,
          checkout_id: dodo_response.checkout_id,
          checkout_url: dodo_response.checkout_url,
          metadata: %{
            dodo_session_id: dodo_response.checkout_id,
            created_at: DateTime.utc_now() |> DateTime.to_iso8601()
          }
        }

        Logger.info("[DodoProvider] Checkout session created successfully",
          checkout_id: standardized_response.checkout_id
        )

        {:ok, standardized_response}

      {:error, reason} = error ->
        Logger.error("[DodoProvider] Checkout creation failed",
          error: inspect(reason)
        )

        error
    end
  end

  @doc """
  Verifies webhook signature from Dodo Payments.

  Uses HMAC SHA256 verification with the webhook secret.
  Expects signature in format: "sha256=<hex_digest>" or just "<hex_digest>".

  ## Parameters
  - payload: Raw webhook payload binary
  - signature: Signature header value
  - secret: Webhook secret for verification

  ## Returns
  - {:ok, :verified} - Signature is valid
  - {:error, :invalid_signature | term()} - Signature verification failed
  """
  @impl true
  def verify_webhook(payload, signature, secret) do
    Logger.debug("[DodoProvider] Verifying webhook signature",
      payload_size: byte_size(payload),
      signature_format: signature_format(signature)
    )

    try do
      # Extract hex digest from signature
      hex_digest =
        case signature do
          "sha256=" <> digest ->
            digest

          digest when is_binary(digest) ->
            digest

          _ ->
            Logger.warning("[DodoProvider] Invalid signature format",
              signature: signature
            )

            # Return early with error
            nil
        end

      # Return early if invalid signature format
      if is_nil(hex_digest) do
        {:error, :invalid_signature_format}
      else
        # Calculate expected signature
        expected_signature =
          :crypto.mac(:hmac, :sha256, secret, payload)
          |> Base.encode16(case: :lower)

        # Constant-time comparison to prevent timing attacks
        if secure_compare(hex_digest, expected_signature) do
          Logger.debug("[DodoProvider] Webhook signature verified successfully")
          {:ok, :verified}
        else
          Logger.warning("[DodoProvider] Webhook signature verification failed",
            expected_length: String.length(expected_signature),
            received_length: String.length(hex_digest)
          )

          {:error, :invalid_signature}
        end
      end
    rescue
      e in [ArgumentError, RuntimeError, FunctionClauseError] ->
        Logger.error("[DodoProvider] Webhook signature verification exception",
          error: inspect(e),
          signature: signature
        )

        {:error, {:verification_error, e}}
    end
  end

  @doc """
  Parses Dodo webhook event and transforms to internal format.

  Transforms Dodo-specific event structure to standardized internal
  event format compatible with existing billing pipeline.

  ## Parameters
  - event: Dodo webhook event map

  ## Returns
  - {:ok, map()} - Transformed internal event
  - {:error, term()} - Transformation error

  ## Event Mappings
  - checkout.session.completed → subscription_created
  - subscription.created → subscription_created
  - subscription.updated → subscription_updated
  - subscription.deleted → subscription_canceled
  - payment_intent.succeeded → payment_succeeded
  - payment_intent.failed → payment_failed
  """
  @impl true
  def parse_event(dodo_event) do
    event_type = Map.get(dodo_event, "type")

    Logger.debug("[DodoProvider] Parsing Dodo webhook event",
      type: event_type,
      keys: Map.keys(dodo_event)
    )

    case event_type do
      "checkout.session.completed" ->
        transform_checkout_completed(dodo_event)

      "subscription.created" ->
        transform_subscription_created(dodo_event)

      "subscription.updated" ->
        transform_subscription_updated(dodo_event)

      "subscription.deleted" ->
        transform_subscription_canceled(dodo_event)

      "payment_intent.succeeded" ->
        transform_payment_succeeded(dodo_event)

      "payment_intent.failed" ->
        transform_payment_failed(dodo_event)

      unknown_type ->
        Logger.warning("[DodoProvider] Unknown event type",
          type: unknown_type,
          event: inspect(dodo_event)
        )

        # Return generic event for unknown types
        {:ok,
         %{
           type: :unknown_event,
           provider: :dodo,
           original_type: unknown_type,
           data: dodo_event,
           timestamp: DateTime.utc_now()
         }}
    end
  end

  # Private Functions

  defp signature_format(signature) do
    cond do
      String.starts_with?(signature, "sha256=") -> "sha256_prefixed"
      String.match?(signature, ~r/^[a-fA-F0-9]{64}$/) -> "hex_digest"
      true -> "unknown"
    end
  end

  defp secure_compare(a, b) when is_binary(a) and is_binary(b) do
    if String.length(a) != String.length(b) do
      false
    else
      # Constant-time comparison
      a_bytes = :binary.bin_to_list(a)
      b_bytes = :binary.bin_to_list(b)

      Enum.zip(a_bytes, b_bytes)
      |> Enum.map(fn {x, y} -> Bitwise.bxor(x, y) end)
      |> Enum.reduce(0, &Bitwise.bor/2)
      |> Kernel.==(0)
    end
  end

  defp secure_compare(_a, _b), do: false

  # Event transformation functions

  defp transform_checkout_completed(dodo_event) do
    data = Map.get(dodo_event, "data", %{})
    object = Map.get(data, "object", %{})

    internal_event = %{
      type: :subscription_created,
      provider: :dodo,
      data: %{
        customer_id: Map.get(object, "customer"),
        subscription_id: Map.get(object, "subscription"),
        checkout_session_id: Map.get(object, "id"),
        amount_total: Map.get(object, "amount_total"),
        currency: Map.get(object, "currency", "usd"),
        metadata: Map.get(object, "metadata", %{})
      },
      timestamp: parse_timestamp(dodo_event),
      original_event: dodo_event
    }

    Logger.debug("[DodoProvider] Transformed checkout.session.completed",
      subscription_id: internal_event.data.subscription_id
    )

    {:ok, internal_event}
  end

  defp transform_subscription_created(dodo_event) do
    data = Map.get(dodo_event, "data", %{})
    object = Map.get(data, "object", %{})

    internal_event = %{
      type: :subscription_created,
      provider: :dodo,
      data: %{
        subscription_id: Map.get(object, "id"),
        customer_id: Map.get(object, "customer"),
        status: Map.get(object, "status"),
        current_period_start: Map.get(object, "current_period_start"),
        current_period_end: Map.get(object, "current_period_end"),
        metadata: Map.get(object, "metadata", %{})
      },
      timestamp: parse_timestamp(dodo_event),
      original_event: dodo_event
    }

    {:ok, internal_event}
  end

  defp transform_subscription_updated(dodo_event) do
    data = Map.get(dodo_event, "data", %{})
    object = Map.get(data, "object", %{})

    internal_event = %{
      type: :subscription_updated,
      provider: :dodo,
      data: %{
        subscription_id: Map.get(object, "id"),
        customer_id: Map.get(object, "customer"),
        status: Map.get(object, "status"),
        current_period_start: Map.get(object, "current_period_start"),
        current_period_end: Map.get(object, "current_period_end"),
        metadata: Map.get(object, "metadata", %{})
      },
      timestamp: parse_timestamp(dodo_event),
      original_event: dodo_event
    }

    {:ok, internal_event}
  end

  defp transform_subscription_canceled(dodo_event) do
    data = Map.get(dodo_event, "data", %{})
    object = Map.get(data, "object", %{})

    internal_event = %{
      type: :subscription_canceled,
      provider: :dodo,
      data: %{
        subscription_id: Map.get(object, "id"),
        customer_id: Map.get(object, "customer"),
        canceled_at: Map.get(object, "canceled_at"),
        metadata: Map.get(object, "metadata", %{})
      },
      timestamp: parse_timestamp(dodo_event),
      original_event: dodo_event
    }

    {:ok, internal_event}
  end

  defp transform_payment_succeeded(dodo_event) do
    data = Map.get(dodo_event, "data", %{})
    object = Map.get(data, "object", %{})

    internal_event = %{
      type: :payment_succeeded,
      provider: :dodo,
      data: %{
        payment_intent_id: Map.get(object, "id"),
        customer_id: Map.get(object, "customer"),
        amount: Map.get(object, "amount"),
        currency: Map.get(object, "currency"),
        status: Map.get(object, "status"),
        metadata: Map.get(object, "metadata", %{})
      },
      timestamp: parse_timestamp(dodo_event),
      original_event: dodo_event
    }

    {:ok, internal_event}
  end

  defp transform_payment_failed(dodo_event) do
    data = Map.get(dodo_event, "data", %{})
    object = Map.get(data, "object", %{})

    internal_event = %{
      type: :payment_failed,
      provider: :dodo,
      data: %{
        payment_intent_id: Map.get(object, "id"),
        customer_id: Map.get(object, "customer"),
        amount: Map.get(object, "amount"),
        currency: Map.get(object, "currency"),
        status: Map.get(object, "status"),
        last_payment_error: Map.get(object, "last_payment_error"),
        metadata: Map.get(object, "metadata", %{})
      },
      timestamp: parse_timestamp(dodo_event),
      original_event: dodo_event
    }

    {:ok, internal_event}
  end

  defp parse_timestamp(event) do
    case Map.get(event, "created") do
      timestamp when is_integer(timestamp) ->
        DateTime.from_unix!(timestamp)

      nil ->
        DateTime.utc_now()

      _ ->
        DateTime.utc_now()
    end
  rescue
    _e in [ArgumentError, RuntimeError, MatchError] ->
      DateTime.utc_now()
  end
end
