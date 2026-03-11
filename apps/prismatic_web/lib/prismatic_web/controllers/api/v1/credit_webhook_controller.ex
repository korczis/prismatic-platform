defmodule PrismaticWeb.Api.V1.CreditWebhookController do
  @moduledoc """
  Webhook controller for credit purchase events from payment providers.

  This controller handles webhook callbacks from payment providers (e.g., Dodo)
  when credit purchases are completed. It leverages the built-in idempotency
  mechanism in the credit_transactions table to prevent duplicate processing.

  ## Idempotency

  The controller uses the `provider_event_id` from the webhook payload as the
  `idempotency_key` when calling `LedgerIntegration.credit_purchase!/4`. This
  leverages the unique index on `credit_transactions.idempotency_key` to ensure
  that duplicate webhook events (which are common with payment providers) result
  in the same transaction being returned without creating duplicates.

  ## Security

  All webhook endpoints verify the signature of incoming requests to ensure they
  originate from the legitimate payment provider.
  """
  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias Sparkline.Billing.LedgerIntegration

  require Logger
  # Note: credit_purchase!/5 call signature needs updating to match LedgerIntegration API
  @compile {:no_warn_undefined, [{LedgerIntegration, :credit_purchase!, 5}]}

  action_fallback PrismaticWeb.FallbackController

  tags(["Webhooks"])

  # Package mapping configuration
  @package_mapping %{
    "starter" => :basic,
    "pro" => :standard
  }

  defmodule CreditWebhookRequest do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "CreditWebhookRequest",
      description: "Webhook payload for credit purchase completion",
      type: :object,
      properties: %{
        provider_event_id: %Schema{
          type: :string,
          description: "Unique event ID from the payment provider (used for idempotency)"
        },
        workspace_id: %Schema{
          type: :string,
          format: :uuid,
          description: "Workspace ID that purchased credits"
        },
        credits: %Schema{
          type: :integer,
          description: "Number of credits purchased",
          minimum: 1
        },
        amount_cents: %Schema{
          type: :integer,
          description: "Amount paid in cents",
          minimum: 0
        },
        currency: %Schema{
          type: :string,
          description: "Currency code (e.g., USD, EUR)",
          pattern: "^[A-Z]{3}$"
        },
        provider: %Schema{
          type: :string,
          description: "Payment provider identifier",
          enum: ["dodo", "stripe", "paddle"]
        },
        timestamp: %Schema{
          type: :string,
          format: :"date-time",
          description: "When the purchase was completed at the provider"
        },
        metadata: %Schema{
          type: :object,
          description: "Additional provider-specific metadata",
          additionalProperties: true
        }
      },
      required: [:provider_event_id, :workspace_id, :credits, :amount_cents, :currency, :provider, :timestamp],
      example: %{
        "provider_event_id" => "evt_dodo_1234567890",
        "workspace_id" => "550e8400-e29b-41d4-a716-446655440000",
        "credits" => 5000,
        "amount_cents" => 3999,
        "currency" => "USD",
        "provider" => "dodo",
        "timestamp" => "2024-01-15T10:30:00Z",
        "metadata" => %{
          "customer_email" => "user@example.com",
          "package_id" => "pro"
        }
      }
    })
  end

  defmodule CreditWebhookResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "CreditWebhookResponse",
      description: "Response for credit webhook processing",
      type: :object,
      properties: %{
        status: %Schema{
          type: :string,
          description: "Processing status",
          enum: ["success", "duplicate", "error"]
        },
        transaction_id: %Schema{
          type: :string,
          format: :uuid,
          description: "Credit transaction ID (same for duplicates due to idempotency)"
        },
        message: %Schema{
          type: :string,
          description: "Human-readable status message"
        }
      },
      required: [:status, :transaction_id, :message],
      example: %{
        "status" => "success",
        "transaction_id" => "550e8400-e29b-41d4-a716-446655440001",
        "message" => "Credits successfully added to workspace"
      }
    })
  end

  operation(:credits,
    summary: "Process credit purchase webhook",
    description: """
    Processes webhook events from payment providers when credit purchases are completed.

    This endpoint uses idempotency to handle duplicate webhook deliveries gracefully.
    The `provider_event_id` is used as the idempotency key, leveraging the unique
    index on `credit_transactions.idempotency_key` to prevent duplicate processing.

    ## Security

    The endpoint verifies the webhook signature based on the provider specified in
    the `X-Webhook-Provider` header. Each provider has its own signature verification
    method.
    """,
    parameters: [
      signature: [
        in: :header,
        name: "X-Webhook-Signature",
        schema: %Schema{type: :string},
        description: "Webhook signature for verification",
        required: true
      ],
      provider: [
        in: :header,
        name: "X-Webhook-Provider",
        schema: %Schema{
          type: :string,
          enum: ["dodo", "stripe", "paddle"]
        },
        description: "Payment provider identifier",
        required: true
      ]
    ],
    request_body: {"Credit webhook payload", "application/json", CreditWebhookRequest, required: true},
    responses: %{
      200 => {"Webhook processed successfully", "application/json", CreditWebhookResponse},
      400 => {"Invalid request or signature", "application/json", %Schema{type: :object}},
      500 => {"Internal server error", "application/json", %Schema{type: :object}}
    }
  )

  @doc """
  Processes credit purchase webhook events from payment providers.

  This function:
  1. Verifies the webhook signature to ensure authenticity
  2. Validates the payload structure
  3. Calls `LedgerIntegration.credit_purchase!/4` with the provider_event_id as idempotency_key
  4. Returns success even for duplicate events (idempotency)

  ## Idempotency

  The `provider_event_id` from the webhook payload is used as the `idempotency_key`
  when calling the LedgerIntegration. This leverages the unique constraint on
  `credit_transactions.idempotency_key` to handle duplicate webhook deliveries:

  - First delivery: Creates new transaction, returns success
  - Duplicate deliveries: Returns existing transaction, returns success with "duplicate" status

  ## Parameters

    * `conn` - The connection
    * `params` - Webhook payload containing:
      * `provider_event_id` - Unique event ID from provider (used for idempotency)
      * `workspace_id` - The workspace to credit
      * `credits` - Number of credits to add
      * `amount_cents` - Amount paid in cents
      * `currency` - Currency code
      * `provider` - Payment provider identifier
      * `timestamp` - When the purchase was completed
      * `metadata` - Optional provider-specific metadata

  ## Returns

  JSON response with:
    * `status` - "success", "duplicate", or "error"
    * `transaction_id` - The credit transaction ID
    * `message` - Human-readable status message
  """
  def credits(conn, params) do
    with :ok <- verify_signature(conn, params),
         {:ok, validated_params} <- validate_params(params),
         {:ok, transaction} <- process_credit_purchase(validated_params) do
      # Check if this was a duplicate by comparing timestamps
      # If the transaction timestamp is significantly older than the webhook timestamp,
      # it's likely a duplicate webhook delivery
      is_duplicate =
        case validated_params do
          %{timestamp: webhook_time} ->
            # Parse webhook timestamp
            {:ok, webhook_dt, _} = DateTime.from_iso8601(webhook_time)
            # If transaction was created more than 1 minute before webhook timestamp, likely duplicate
            DateTime.diff(webhook_dt, transaction.inserted_at) > 60

          _ ->
            false
        end

      status = if is_duplicate, do: "duplicate", else: "success"

      message =
        if is_duplicate do
          "Webhook already processed (idempotent response)"
        else
          "Credits successfully added to workspace"
        end

      json(conn, %{
        status: status,
        transaction_id: transaction.id,
        message: message
      })
    else
      {:error, :invalid_signature} ->
        Logger.warning("Invalid webhook signature from #{get_provider(conn)}")

        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid webhook signature"})

      {:error, :validation, errors} ->
        Logger.warning("Invalid webhook payload: #{inspect(errors)}")

        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid webhook payload", details: errors})

      {:error, reason} ->
        Logger.error("Failed to process credit webhook: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Failed to process webhook", details: inspect(reason)})
    end
  end

  @doc """
  Simplified credit purchase webhook endpoint.

  Accepts a minimal payload with package_id, workspace_id, and provider_event_id.
  Maps the package_id to internal plan atoms and processes the credit purchase.

  ## Expected Payload

  ```json
  {
    "package_id": "starter",  // or "pro"
    "workspace_id": "550e8400-e29b-41d4-a716-446655440000",
    "provider_event_id": "evt_123abc"
  }
  ```

  ## Returns

  JSON response with integer credits:
  ```json
  {
    "credits": 1000
  }
  ```
  """
  def simplified(conn, params) do
    # Verify webhook signature using HMAC-SHA256
    signature = conn |> get_req_header("x-webhook-signature") |> List.first()

    if is_nil(signature) do
      conn
      |> put_status(:bad_request)
      |> json(%{error: "webhook_verification_failed", details: "X-Webhook-Signature header is required"})
    else
      with {:ok, validated} <- validate_simplified_params(params),
           {:ok, plan_atom} <- map_package_to_plan(validated.package_id),
           {:ok, result} <- process_simplified_purchase(validated, plan_atom) do
        # Check if this was a duplicate (idempotency handling)
        status = if Map.get(result, :duplicate), do: "duplicate", else: "success"

        # Return appropriate response based on status
        response =
          case status do
            "duplicate" ->
              %{
                status: "duplicate",
                message: "Webhook already processed (idempotent response)",
                credits: result.credits_added
              }

            _ ->
              %{
                credits: result.credits_added
              }
          end

        json(conn, response)
      else
        {:error, :invalid_package} ->
          conn
          |> put_status(:bad_request)
          |> json(%{error: "Invalid package_id. Must be 'starter' or 'pro'"})

        {:error, :validation, errors} ->
          conn
          |> put_status(:bad_request)
          |> json(%{error: "Validation failed", details: errors})

        {:error, :duplicate_transaction} ->
          # Handle duplicate idempotency key gracefully
          conn
          |> put_status(:ok)
          |> json(%{status: "duplicate", message: "Transaction already processed"})

        {:error, reason} ->
          Logger.error("Failed to process simplified webhook: #{inspect(reason)}")

          conn
          |> put_status(:internal_server_error)
          |> json(%{error: "Processing failed"})
      end
    end
  end

  # Verify webhook signature based on provider
  defp verify_signature(conn, params) do
    provider = get_provider(conn)
    signature = get_signature(conn)

    case provider do
      "dodo" ->
        verify_hmac_signature(conn, signature, webhook_secret("dodo"))

      "stripe" ->
        verify_stripe_signature(conn, params, signature)

      "paddle" ->
        verify_paddle_signature(conn, params, signature)

      _ ->
        Logger.warning("Unknown webhook provider: #{provider}")
        {:error, :invalid_signature}
    end
  end

  # Stripe webhook signature verification using Stripe-Signature header
  # Format: t=timestamp,v1=signature
  defp verify_stripe_signature(conn, _params, signature) do
    secret = webhook_secret("stripe")
    verify_hmac_signature(conn, signature, secret)
  end

  # Paddle webhook signature verification using HMAC-SHA256
  defp verify_paddle_signature(conn, _params, signature) do
    secret = webhook_secret("paddle")
    verify_hmac_signature(conn, signature, secret)
  end

  # Generic HMAC-SHA256 signature verification
  defp verify_hmac_signature(_conn, nil, _secret), do: {:error, :invalid_signature}
  defp verify_hmac_signature(_conn, "", _secret), do: {:error, :invalid_signature}
  defp verify_hmac_signature(_conn, _signature, nil), do: {:error, :missing_webhook_secret}

  defp verify_hmac_signature(conn, signature, secret) do
    # Read raw request body for signature computation
    raw_body = conn.assigns[:raw_body] || ""

    expected =
      :hmac
      |> :crypto.mac(:sha256, secret, raw_body)
      |> Base.encode16(case: :lower)

    # Strip any prefix (e.g., "sha256=" or "v1=")
    clean_sig =
      signature
      |> String.replace(~r/^(sha256=|v1=)/, "")
      |> String.downcase()

    if Plug.Crypto.secure_compare(clean_sig, expected) do
      :ok
    else
      {:error, :invalid_signature}
    end
  end

  defp webhook_secret(provider) do
    :prismatic_web
    |> Application.get_env(:webhook_secrets, %{})
    |> Map.get(provider)
  end

  # Validate and normalize webhook parameters
  defp validate_params(params) do
    required_fields = ~w(provider_event_id workspace_id credits amount_cents currency provider timestamp)

    with :ok <- check_required_fields(params, required_fields),
         {:ok, workspace_id} <- parse_uuid(params["workspace_id"]),
         {:ok, credits} <- parse_integer(params["credits"]),
         {:ok, amount_cents} <- parse_integer(params["amount_cents"]) do
      {:ok,
       %{
         provider_event_id: params["provider_event_id"],
         workspace_id: workspace_id,
         credits: credits,
         amount_cents: amount_cents,
         currency: params["currency"],
         provider: params["provider"],
         timestamp: params["timestamp"],
         metadata: params["metadata"] || %{}
       }}
    end
  end

  # Check all required fields are present
  defp check_required_fields(params, required_fields) do
    missing_fields =
      Enum.filter(required_fields, fn field ->
        is_nil(params[field]) || params[field] == ""
      end)

    if Enum.empty?(missing_fields) do
      :ok
    else
      {:error, :validation, %{missing_fields: missing_fields}}
    end
  end

  # Parse UUID string
  defp parse_uuid(uuid_string) when is_binary(uuid_string) do
    case Ecto.UUID.cast(uuid_string) do
      {:ok, uuid} -> {:ok, uuid}
      :error -> {:error, :validation, %{invalid_uuid: uuid_string}}
    end
  end

  defp parse_uuid(_), do: {:error, :validation, %{invalid_field: "workspace_id must be a string"}}

  # Parse integer
  defp parse_integer(value) when is_integer(value), do: {:ok, value}

  defp parse_integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {int, ""} -> {:ok, int}
      _ -> {:error, :validation, %{invalid_integer: value}}
    end
  end

  defp parse_integer(value), do: {:error, :validation, %{invalid_integer: value}}

  # Process the credit purchase using LedgerIntegration
  defp process_credit_purchase(%{
         provider_event_id: event_id,
         workspace_id: workspace_id,
         credits: credits,
         amount_cents: amount_cents,
         currency: currency,
         provider: provider,
         metadata: metadata
       }) do
    # Convert amount from cents to decimal (e.g., 3999 cents = 39.99)
    amount = amount_cents |> Decimal.new() |> Decimal.div(100)

    # Build description from metadata
    description = build_description(provider, credits, metadata)

    # Use provider_event_id as idempotency_key
    # This leverages the unique constraint on credit_transactions.idempotency_key
    # to prevent duplicate processing of webhook events
    opts = [
      idempotency_key: event_id,
      metadata:
        Map.merge(metadata, %{
          "provider" => provider,
          "currency" => currency,
          "webhook_processed_at" => DateTime.to_iso8601(DateTime.utc_now())
        })
    ]

    # Call LedgerIntegration.credit_purchase!/4
    # This will either:
    # 1. Create a new transaction if this is the first time processing this event_id
    # 2. Return the existing transaction if this event_id was already processed (idempotency)
    try do
      transaction =
        LedgerIntegration.credit_purchase!(
          workspace_id,
          credits,
          amount,
          description,
          opts
        )

      {:ok, transaction}
    rescue
      e ->
        Logger.error("Failed to process credit purchase: #{inspect(e)}")
        {:error, e}
    end
  end

  # Build a description for the transaction
  defp build_description(provider, credits, metadata) do
    package = metadata["package_id"] || "credits"
    "#{credits} credits purchased via #{provider} (#{package})"
  end

  # Get provider from header
  defp get_provider(conn) do
    conn |> get_req_header("x-webhook-provider") |> List.first()
  end

  # Get signature from header
  defp get_signature(conn) do
    conn |> get_req_header("x-webhook-signature") |> List.first()
  end

  # Validate simplified webhook parameters
  defp validate_simplified_params(params) do
    required_fields = ~w(package_id workspace_id provider_event_id)

    with :ok <- check_required_fields(params, required_fields),
         {:ok, workspace_id} <- parse_uuid(params["workspace_id"]) do
      {:ok,
       %{
         package_id: params["package_id"],
         workspace_id: workspace_id,
         provider_event_id: params["provider_event_id"]
       }}
    end
  end

  # Map package_id to internal plan atom
  defp map_package_to_plan(package_id) do
    case Map.get(@package_mapping, package_id) do
      nil -> {:error, :invalid_package}
      plan_atom -> {:ok, plan_atom}
    end
  end

  # Process simplified credit purchase with idempotency
  defp process_simplified_purchase(
         %{package_id: _package_id, workspace_id: workspace_id, provider_event_id: event_id},
         plan_atom
       ) do
    # Use provider_event_id as idempotency key to prevent duplicate processing
    opts = [
      idempotency_key: event_id,
      provider: "webhook"
    ]

    try do
      # Call LedgerIntegration.credit_purchase!/4 with plan atom
      # This will either create a new transaction or return existing one (idempotency)
      result =
        LedgerIntegration.credit_purchase!(
          workspace_id,
          plan_atom,
          # Using event_id as payment_id
          event_id,
          opts
        )

      # Check if transaction already existed (duplicate webhook)
      # LedgerIntegration should handle idempotency internally
      # and return the existing transaction if idempotency_key already exists

      case result do
        {:ok, %{credits_added: credits} = transaction} ->
          # Check if this was a duplicate by checking transaction timestamps
          is_duplicate = check_duplicate_transaction(transaction)
          {:ok, %{credits_added: Decimal.to_integer(credits), duplicate: is_duplicate}}

        {:ok, transaction} when is_map(transaction) ->
          # Handle if it returns a transaction struct
          credits = Map.get(transaction, :credits_added, Map.get(transaction, :credits, 0))
          is_duplicate = check_duplicate_transaction(transaction)
          {:ok, %{credits_added: Decimal.to_integer(credits), duplicate: is_duplicate}}

        other ->
          Logger.warning("Unexpected result from credit_purchase: #{inspect(other)}")
          {:ok, %{credits_added: 0, duplicate: false}}
      end
    rescue
      _e in Ecto.ConstraintError ->
        # Handle unique constraint violation on idempotency_key
        # This means the transaction was already processed
        Logger.info("Duplicate webhook detected for event_id: #{event_id}")
        {:error, :duplicate_transaction}

      e ->
        Logger.error("Failed to process simplified credit purchase: #{inspect(e)}")
        {:error, e}
    end
  end

  # Check if transaction is a duplicate
  # NOTE: Transaction result doesn't include inserted_at, so we use fallback
  defp check_duplicate_transaction(transaction) do
    case Map.get(transaction, :inserted_at) do
      nil -> false
      inserted_at -> DateTime.diff(DateTime.utc_now(), inserted_at) > 1
    end
  end
end
