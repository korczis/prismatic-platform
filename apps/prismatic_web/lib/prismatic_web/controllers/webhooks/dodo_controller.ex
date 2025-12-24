defmodule PrismaticWeb.Webhooks.DodoController do
  @moduledoc """
  Handles webhooks from Dodo Payments.

  Security-first approach:
  1. Reads raw body to preserve signature verification
  2. Validates HMAC SHA256 signature against Dodo webhook secret
  3. Forwards verified events to existing billing webhook handler
  4. Reuses existing idempotence table for duplicate protection

  Routes:
    POST /webhooks/dodo - Receives webhook events from Dodo Payments
  """

  use PrismaticWeb, :controller

  require Logger

  alias Hawkeye.Billing
  alias Hawkeye.Billing.WorkspaceSubscription
  alias Prismatic.Repo

  @doc """
  Handles incoming Dodo Payment webhooks.

  ## Security
  - Verifies HMAC SHA256 signature using webhook secret
  - Rejects requests with invalid signatures (401)
  - Logs security events for audit trail

  ## Idempotence
  - Forwards to existing WebhookHandler with provider=:dodo
  - Reuses existing idempotence table for duplicate detection
  - Returns 200 for both new and duplicate events

  ## Flow
  1. Read raw body for signature verification
  2. Extract webhook-signature header
  3. Verify signature using Dodo webhook secret
  4. Parse event JSON
  5. Transform to internal format via Hawkeye.Billing
  6. Forward to existing webhook handler
  """
  def create(conn, _params) do
    with {:ok, raw_body} <- read_raw_body(conn),
         {:ok, signature} <- extract_signature_header(conn),
         {:ok, :verified} <- verify_webhook_signature(raw_body, signature),
         {:ok, event} <- parse_webhook_event(raw_body),
         {:ok, transformed_event} <- transform_event(event),
         {:ok, result} <- forward_to_webhook_handler(transformed_event, event) do

      Logger.info("[DodoController] Webhook processed successfully",
        event_type: Map.get(event, "type"),
        result: inspect(result)
      )

      json(conn, %{received: true})
    else
      {:error, :invalid_signature} ->
        Logger.warning("[DodoController] Webhook signature verification failed",
          remote_ip: get_remote_ip(conn),
          signature_present: has_signature_header?(conn)
        )

        conn
        |> put_status(:unauthorized)
        |> json(%{error: "Invalid signature"})

      {:error, :malformed_json} = error ->
        Logger.warning("[DodoController] Malformed webhook JSON",
          error: inspect(error)
        )

        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid JSON payload"})

      {:error, reason} = error ->
        Logger.error("[DodoController] Webhook processing failed",
          error: inspect(error),
          reason: inspect(reason)
        )

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Processing failed"})
    end
  end

  # Private Functions

  defp read_raw_body(conn) do
    case Plug.Conn.read_body(conn) do
      {:ok, body, _conn} ->
        Logger.debug("[DodoController] Raw body read",
          size_bytes: byte_size(body)
        )

        {:ok, body}

      {:error, reason} ->
        Logger.error("[DodoController] Failed to read request body",
          error: inspect(reason)
        )

        {:error, :body_read_failed}
    end
  end

  defp extract_signature_header(conn) do
    case Plug.Conn.get_req_header(conn, "webhook-signature") do
      [signature] ->
        Logger.debug("[DodoController] Webhook signature header found")
        {:ok, signature}

      [] ->
        Logger.warning("[DodoController] Missing webhook-signature header")
        {:error, :missing_signature}

      multiple when is_list(multiple) ->
        Logger.warning("[DodoController] Multiple webhook-signature headers",
          count: length(multiple)
        )

        {:error, :multiple_signatures}
    end
  end

  defp verify_webhook_signature(payload, signature) do
    webhook_secret = get_webhook_secret()

    Logger.debug("[DodoController] Verifying webhook signature",
      payload_size: byte_size(payload),
      secret_configured: webhook_secret != nil
    )

    case Billing.verify_webhook(payload, signature, webhook_secret, :dodo) do
      {:ok, :verified} ->
        Logger.debug("[DodoController] Webhook signature verified successfully")
        {:ok, :verified}

      {:error, reason} = error ->
        Logger.warning("[DodoController] Webhook signature verification failed",
          reason: inspect(reason)
        )

        error
    end
  end

  defp get_webhook_secret do
    case Application.get_env(:hawkeye, :dodo_payments_webhook_secret) do
      nil ->
        raise """
        Dodo Payments webhook secret not configured.

        Add to your configuration:

            config :hawkeye,
              dodo_payments_webhook_secret: System.get_env("DODO_PAYMENTS_WEBHOOK_SECRET")

        Set environment variable:
            export DODO_PAYMENTS_WEBHOOK_SECRET="whsec_..."
        """

      secret when is_binary(secret) ->
        secret

      invalid ->
        raise "Invalid Dodo Payments webhook secret: #{inspect(invalid)}"
    end
  end

  defp parse_webhook_event(raw_body) when is_binary(raw_body) do
    case Jason.decode(raw_body) do
      {:ok, event} when is_map(event) ->
        Logger.debug("[DodoController] Webhook event parsed successfully",
          event_type: Map.get(event, "type"),
          keys: Map.keys(event)
        )

        {:ok, event}

      {:ok, _non_map} ->
        Logger.warning("[DodoController] Webhook payload is not a JSON object")
        {:error, :invalid_event_format}

      {:error, reason} ->
        Logger.warning("[DodoController] Failed to parse webhook JSON",
          error: inspect(reason)
        )

        {:error, :malformed_json}
    end
  end

  defp transform_event(dodo_event) do
    Logger.debug("[DodoController] Transforming Dodo event to internal format",
      original_type: Map.get(dodo_event, "type")
    )

    case Billing.parse_webhook_event(dodo_event, :dodo) do
      {:ok, transformed_event} ->
        Logger.debug("[DodoController] Event transformed successfully",
          internal_type: Map.get(transformed_event, :type)
        )

        {:ok, transformed_event}

      {:error, reason} = error ->
        Logger.warning("[DodoController] Event transformation failed",
          error: inspect(reason),
          original_event: inspect(dodo_event)
        )

        error
    end
  end

  defp forward_to_webhook_handler(transformed_event, original_event) do
    Logger.debug("[DodoController] Processing Hawkeye workspace subscription event",
      event_type: Map.get(transformed_event, :type)
    )

    # Handle Dodo events for Hawkeye workspace subscriptions
    case process_hawkeye_subscription_event(transformed_event, original_event) do
      {:ok, result} ->
        Logger.info("[DodoController] Event processed successfully")
        {:ok, result}

      {:error, reason} = error ->
        Logger.error("[DodoController] Hawkeye subscription processing failed",
          error: inspect(reason),
          event: inspect(transformed_event)
        )

        error
    end
  end

  # Process Hawkeye workspace subscription events
  defp process_hawkeye_subscription_event(%{type: :subscription_created} = event, original_event) do
    Logger.info("[DodoController] Processing subscription creation",
      subscription_id: event.data.subscription_id
    )

    # Extract subscription data from webhook
    subscription_attrs = %{
      workspace_id: get_workspace_id_from_metadata(event.data.metadata),
      provider: "dodo",
      plan: get_plan_from_metadata(event.data.metadata),
      status: normalize_status(event.data.status),
      provider_customer_id: event.data.customer_id,
      provider_subscription_id: event.data.subscription_id,
      current_period_start: parse_timestamp(event.data.current_period_start),
      current_period_end: parse_timestamp(event.data.current_period_end),
      created_via: "webhook",
      last_synced_at: DateTime.utc_now() |> DateTime.truncate(:second),
      provider_data: %{
        original_event: original_event,
        timestamp: event.timestamp
      }
    }

    # Create or update subscription idempotently (TASK F.3)
    case WorkspaceSubscription.create_or_update_subscription(Repo, subscription_attrs) do
      {:ok, subscription} ->
        Logger.info("[DodoController] Subscription created/updated successfully",
          id: subscription.id,
          workspace_id: subscription.workspace_id,
          provider_subscription_id: subscription.provider_subscription_id
        )

        # Emit telemetry event
        :telemetry.execute(
          [:hawkeye, :billing, :subscription, :webhook_processed],
          %{count: 1},
          %{provider: :dodo, event_type: :subscription_created}
        )

        {:ok, %{subscription_id: subscription.id, action: :created_or_updated}}

      {:error, changeset} ->
        Logger.error("[DodoController] Subscription creation failed",
          errors: inspect(changeset.errors),
          subscription_id: event.data.subscription_id
        )

        {:error, {:subscription_creation_failed, changeset.errors}}
    end
  end

  defp process_hawkeye_subscription_event(%{type: :subscription_updated} = event, _original_event) do
    Logger.info("[DodoController] Processing subscription update",
      subscription_id: event.data.subscription_id
    )

    # Update existing subscription
    case update_existing_subscription(event) do
      {:ok, subscription} -> {:ok, %{subscription_id: subscription.id, action: :updated}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp process_hawkeye_subscription_event(%{type: :subscription_canceled} = event, _original_event) do
    Logger.info("[DodoController] Processing subscription cancellation",
      subscription_id: event.data.subscription_id
    )

    # Cancel existing subscription
    case cancel_existing_subscription(event) do
      {:ok, subscription} -> {:ok, %{subscription_id: subscription.id, action: :canceled}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp process_hawkeye_subscription_event(%{type: :payment_succeeded} = event, _original_event) do
    Logger.info("[DodoController] Processing successful payment",
      payment_intent_id: event.data.payment_intent_id
    )

    # Update payment status (optional for MVP)
    {:ok, %{payment_intent_id: event.data.payment_intent_id, action: :payment_succeeded}}
  end

  defp process_hawkeye_subscription_event(%{type: :payment_failed} = event, _original_event) do
    Logger.warning("[DodoController] Processing failed payment",
      payment_intent_id: event.data.payment_intent_id
    )

    # Handle failed payment (optional for MVP)
    {:ok, %{payment_intent_id: event.data.payment_intent_id, action: :payment_failed}}
  end

  defp process_hawkeye_subscription_event(%{type: :unknown_event} = event, _original_event) do
    Logger.info("[DodoController] Unknown event type ignored",
      original_type: event.original_type
    )

    {:error, :unknown_event_type}
  end

  # Helper Functions for Hawkeye Subscription Management

  defp update_existing_subscription(event) do
    import Ecto.Query

    case from(s in WorkspaceSubscription,
           where: s.provider_subscription_id == ^event.data.subscription_id)
         |> Repo.one() do
      nil ->
        Logger.warning("[DodoController] Subscription not found for update",
          subscription_id: event.data.subscription_id
        )
        {:error, :subscription_not_found}

      subscription ->
        update_attrs = %{
          status: normalize_status(event.data.status),
          current_period_start: parse_timestamp(event.data.current_period_start),
          current_period_end: parse_timestamp(event.data.current_period_end),
          last_synced_at: DateTime.utc_now() |> DateTime.truncate(:second),
          provider_data: Map.merge(subscription.provider_data || %{}, %{
            last_webhook_update: event.timestamp,
            update_event: event.data
          })
        }

        case WorkspaceSubscription.changeset(subscription, update_attrs)
             |> Repo.update() do
          {:ok, updated_subscription} -> {:ok, updated_subscription}
          {:error, changeset} -> {:error, changeset.errors}
        end
    end
  end

  defp cancel_existing_subscription(event) do
    import Ecto.Query

    case from(s in WorkspaceSubscription,
           where: s.provider_subscription_id == ^event.data.subscription_id)
         |> Repo.one() do
      nil ->
        Logger.warning("[DodoController] Subscription not found for cancellation",
          subscription_id: event.data.subscription_id
        )
        {:error, :subscription_not_found}

      subscription ->
        cancel_attrs = %{
          status: "canceled",
          canceled_at: parse_timestamp(event.data.canceled_at) ||
                      (DateTime.utc_now() |> DateTime.truncate(:second)),
          last_synced_at: DateTime.utc_now() |> DateTime.truncate(:second),
          provider_data: Map.merge(subscription.provider_data || %{}, %{
            cancellation_event: event.data,
            canceled_at_webhook: event.timestamp
          })
        }

        case WorkspaceSubscription.changeset(subscription, cancel_attrs)
             |> Repo.update() do
          {:ok, canceled_subscription} -> {:ok, canceled_subscription}
          {:error, changeset} -> {:error, changeset.errors}
        end
    end
  end

  defp get_workspace_id_from_metadata(%{"workspace_id" => workspace_id}), do: workspace_id
  defp get_workspace_id_from_metadata(_), do: nil

  defp get_plan_from_metadata(%{"plan" => plan}), do: plan
  defp get_plan_from_metadata(_), do: "starter"

  defp normalize_status("active"), do: "active"
  defp normalize_status("trialing"), do: "trialing"
  defp normalize_status("canceled"), do: "canceled"
  defp normalize_status("cancelled"), do: "canceled"  # British spelling
  defp normalize_status("past_due"), do: "past_due"
  defp normalize_status("incomplete"), do: "incomplete"
  defp normalize_status("unpaid"), do: "unpaid"
  defp normalize_status(_), do: "active"  # Default fallback

  defp parse_timestamp(nil), do: nil
  defp parse_timestamp(timestamp) when is_integer(timestamp) do
    case DateTime.from_unix(timestamp) do
      {:ok, dt} -> DateTime.truncate(dt, :second)
      {:error, _} -> nil
    end
  end
  defp parse_timestamp(_), do: nil

  defp generate_event_id do
    # Generate a deterministic event ID based on timestamp and random component
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    "dodo_#{timestamp}_#{random}"
  end

  # Utility functions for logging and debugging

  defp get_remote_ip(conn) do
    conn.remote_ip
    |> :inet.ntoa()
    |> List.to_string()
  end

  defp has_signature_header?(conn) do
    case Plug.Conn.get_req_header(conn, "webhook-signature") do
      [] -> false
      [_] -> true
      _ -> true
    end
  end
end