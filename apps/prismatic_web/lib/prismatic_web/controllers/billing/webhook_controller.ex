defmodule PrismaticWeb.Billing.WebhookController do
  @moduledoc """
  Handles Stripe webhook events with signature verification.

  Processes webhook events for subscription lifecycle, payment events,
  and customer updates. All webhooks are verified using Stripe's signature
  verification to ensure authenticity.

  ## Security

  - Signature verification using Stripe webhook secret
  - Replay attack prevention via event deduplication
  - Raw body parsing for signature validation

  ## Supported Events

  - `customer.subscription.created` - New subscription
  - `customer.subscription.updated` - Subscription changes
  - `customer.subscription.deleted` - Subscription canceled
  - `invoice.payment_succeeded` - Successful payment
  - `invoice.payment_failed` - Failed payment
  - `customer.updated` - Customer information changes
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.Billing.WebhookHandler

  require Logger

  @doc """
  Handles incoming Stripe webhook events.

  Verifies the webhook signature and delegates to the appropriate handler.
  """
  @spec handle_event(term(), term()) :: term()
  def handle_event(conn, _params) do
    with {:ok, payload} <- get_raw_body(conn),
         {:ok, signature} <- get_stripe_signature(conn),
         {:ok, event} <- verify_webhook_signature(payload, signature),
         :ok <- WebhookHandler.handle_event(event) do
      json(conn, %{received: true})
    else
      {:error, :invalid_signature} ->
        Logger.warning("Invalid Stripe webhook signature")

        conn
        |> put_status(:unauthorized)
        |> json(%{error: "Invalid signature"})

      {:error, :duplicate_event} ->
        Logger.info("Duplicate Stripe webhook event (already processed)")

        conn
        |> put_status(:ok)
        |> json(%{received: true, status: "duplicate"})

      {:error, :missing_signature} ->
        Logger.warning("Missing Stripe webhook signature")

        conn
        |> put_status(:bad_request)
        |> json(%{error: "Missing signature"})

      {:error, reason} ->
        Logger.error("Webhook processing failed: #{classify_webhook_error(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{error: "Processing failed"})
    end
  end

  # Get raw body from connection (required for signature verification)
  defp get_raw_body(conn) do
    case conn.assigns[:raw_body] do
      nil ->
        {:error, :missing_raw_body}

      raw_body ->
        {:ok, raw_body}
    end
  end

  # Extract Stripe signature from headers
  defp get_stripe_signature(conn) do
    case get_req_header(conn, "stripe-signature") do
      [signature | _] -> {:ok, signature}
      [] -> {:error, :missing_signature}
    end
  end

  # Verify webhook signature using Stripe library
  defp verify_webhook_signature(payload, signature) do
    webhook_secret = get_webhook_secret()

    case Stripe.Webhook.construct_event(payload, signature, webhook_secret) do
      {:ok, event} ->
        {:ok, event}

      {:error, reason} ->
        Logger.warning("Stripe webhook signature verification failed: #{classify_webhook_error(reason)}")
        {:error, :invalid_signature}
    end
  end

  # Get webhook signing secret from configuration
  defp get_webhook_secret do
    Application.get_env(:stripity_stripe, :webhook_secret) ||
      Application.get_env(:prismatic_web, :stripe_webhook_secret) ||
      System.get_env("STRIPE_WEBHOOK_SECRET") ||
      raise "Stripe webhook secret not configured"
  end

  defp classify_webhook_error(:invalid_signature), do: "invalid_signature"
  defp classify_webhook_error(:missing_signature), do: "missing_signature"
  defp classify_webhook_error(:missing_raw_body), do: "missing_raw_body"
  defp classify_webhook_error(:duplicate_event), do: "duplicate_event"
  defp classify_webhook_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_webhook_error(_), do: "processing_error"
end
