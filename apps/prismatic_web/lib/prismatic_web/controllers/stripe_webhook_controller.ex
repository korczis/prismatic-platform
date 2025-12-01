defmodule PrismaticWeb.StripeWebhookController do
  @moduledoc """
  Controller for handling Stripe webhook events.

  Implements signature verification and event processing for:
  - Subscription lifecycle events
  - Payment success/failure
  - Invoice generation and payment
  - Customer updates
  - Checkout session completion

  All webhook events are logged to billing_events table for audit trail.
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.Billing
  alias PrismaticWeb.Billing.Notifier
  alias PrismaticWeb.Billing.Schemas.BillingEvent
  alias PrismaticWeb.Repo

  require Logger

  @doc """
  Handles incoming Stripe webhook events.

  Verifies signature, processes event, and returns appropriate response.
  """
  @spec handle_webhook(term(), term()) :: term()
  def handle_webhook(conn, _params) do
    # Get raw body (needed for signature verification)
    {:ok, raw_body, _conn} = Plug.Conn.read_body(conn)

    # Get Stripe signature from header
    stripe_signature = conn |> get_req_header("stripe-signature") |> List.first()

    case verify_and_construct_event(raw_body, stripe_signature) do
      {:ok, event} ->
        Logger.info("Received Stripe webhook event: #{event.type}")

        # Process event asynchronously
        Task.start(fn -> process_stripe_event(event) end)

        # Always return 200 to acknowledge receipt
        conn
        |> put_status(:ok)
        |> json(%{received: true})

      {:error, reason} ->
        Logger.error("Stripe webhook verification failed: #{inspect(reason)}")

        conn
        |> put_status(:bad_request)
        |> json(%{error: "Webhook verification failed"})
    end
  end

  # Private functions

  defp verify_and_construct_event(raw_body, signature) do
    webhook_secret = Application.get_env(:stripity_stripe, :webhook_secret)

    if webhook_secret do
      Stripe.Webhook.construct_event(raw_body, signature, webhook_secret)
    else
      Logger.warning("Stripe webhook secret not configured - skipping verification")
      {:error, :webhook_secret_not_configured}
    end
  end

  defp process_stripe_event(event) do
    # Log event to database
    log_event(event)

    # Route to appropriate handler
    case event.type do
      # Subscription events
      "customer.subscription.created" ->
        handle_subscription_created(event)

      "customer.subscription.updated" ->
        handle_subscription_updated(event)

      "customer.subscription.deleted" ->
        handle_subscription_deleted(event)

      "customer.subscription.trial_will_end" ->
        handle_trial_ending(event)

      # Payment events
      "invoice.payment_succeeded" ->
        handle_payment_succeeded(event)

      "invoice.payment_failed" ->
        handle_payment_failed(event)

      # Checkout events
      "checkout.session.completed" ->
        handle_checkout_completed(event)

      # Other events (log only)
      _ ->
        Logger.debug("Unhandled Stripe event type: #{event.type}")
        :ok
    end
  end

  defp log_event(event) do
    event_type = BillingEvent.map_stripe_event_type(event.type) || :subscription_updated

    attrs = %{
      stripe_event_id: event.id,
      event_type: event_type,
      stripe_event_type: event.type,
      event_data: event.data.object,
      stripe_api_version: event.api_version
    }

    case %BillingEvent{}
         |> BillingEvent.changeset(attrs)
         |> Repo.insert() do
      {:ok, _billing_event} ->
        :ok

      {:error, changeset} ->
        Logger.error("Failed to log billing event: #{inspect(changeset.errors)}")
        :error
    end
  end

  defp handle_subscription_created(event) do
    subscription_data = event.data.object

    Logger.info("Processing subscription created: #{subscription_data.id}")

    # Find or create subscription record
    case Billing.get_subscription_by_stripe_id(subscription_data.id) do
      {:ok, _subscription} ->
        Logger.debug("Subscription already exists: #{subscription_data.id}")
        :ok

      {:error, :not_found} ->
        # Create new subscription from Stripe data
        create_subscription_from_stripe(subscription_data)
    end
  end

  defp handle_subscription_updated(event) do
    subscription_data = event.data.object

    Logger.info("Processing subscription updated: #{subscription_data.id}")

    case Billing.get_subscription_by_stripe_id(subscription_data.id) do
      {:ok, subscription} ->
        update_attrs = %{
          status: String.to_existing_atom(subscription_data.status),
          current_period_start: DateTime.from_unix!(subscription_data.current_period_start),
          current_period_end: DateTime.from_unix!(subscription_data.current_period_end),
          trial_end: subscription_data.trial_end && DateTime.from_unix!(subscription_data.trial_end),
          cancel_at_period_end: subscription_data.cancel_at_period_end
        }

        Billing.update_subscription(subscription, update_attrs)

      {:error, :not_found} ->
        Logger.warning("Subscription not found for update: #{subscription_data.id}")
        create_subscription_from_stripe(subscription_data)
    end
  end

  defp handle_subscription_deleted(event) do
    subscription_data = event.data.object

    Logger.info("Processing subscription deleted: #{subscription_data.id}")

    case Billing.get_subscription_by_stripe_id(subscription_data.id) do
      {:ok, subscription} ->
        Billing.update_subscription(subscription, %{
          status: :canceled,
          canceled_at: DateTime.truncate(DateTime.utc_now(), :second)
        })

      {:error, :not_found} ->
        Logger.warning("Subscription not found for deletion: #{subscription_data.id}")
        :ok
    end
  end

  defp handle_trial_ending(event) do
    subscription_data = event.data.object

    Logger.info("Processing trial ending: #{subscription_data.id}")

    # Send trial ending email notification
    case Billing.get_subscription_by_stripe_id(subscription_data.id) do
      {:ok, subscription} ->
        case Notifier.trial_ending_email(subscription) do
          {:ok, _email} ->
            Logger.info("Trial ending email sent successfully",
              subscription_id: subscription.id,
              tenant_id: subscription.tenant_id
            )

            :ok

          {:error, reason} ->
            Logger.error("Failed to send trial ending email",
              subscription_id: subscription.id,
              reason: inspect(reason)
            )

            {:error, reason}
        end

      {:error, :not_found} ->
        Logger.warning("Subscription not found for trial ending: #{subscription_data.id}")
        :ok
    end
  end

  defp handle_payment_succeeded(event) do
    invoice_data = event.data.object

    Logger.info("Processing payment succeeded for invoice: #{invoice_data.id}")

    # Update invoice status if we're tracking it
    # In simple implementation, we just log success
    :ok
  end

  defp handle_payment_failed(event) do
    invoice_data = event.data.object

    Logger.error("Processing payment failed for invoice: #{invoice_data.id}")

    # Update subscription status and send dunning email
    case Billing.get_subscription_by_stripe_id(invoice_data.subscription) do
      {:ok, subscription} ->
        Billing.update_subscription(subscription, %{status: :past_due})

        case Notifier.payment_failed_email(subscription) do
          {:ok, _email} ->
            Logger.info("Payment failed email sent successfully",
              subscription_id: subscription.id,
              tenant_id: subscription.tenant_id
            )

            :ok

          {:error, reason} ->
            Logger.error("Failed to send payment failed email",
              subscription_id: subscription.id,
              reason: inspect(reason)
            )

            {:error, reason}
        end

      {:error, :not_found} ->
        Logger.warning("Subscription not found for payment failure: #{invoice_data.subscription}")
        :ok
    end
  end

  defp handle_checkout_completed(event) do
    session_data = event.data.object

    Logger.info("Processing checkout completed: #{session_data.id}")

    # Extract metadata
    user_id = get_in(session_data, [:metadata, :user_id])
    _tier = get_in(session_data, [:metadata, :tier])

    if user_id && session_data.subscription do
      Logger.info("Checkout completed - User: #{user_id}, Subscription: #{session_data.subscription}")

      # Subscription will be created via subscription.created webhook
      # We just log the successful checkout here
      :ok
    else
      Logger.warning("Checkout completed but missing user_id or subscription")
      :ok
    end
  end

  defp create_subscription_from_stripe(subscription_data) do
    # Extract tenant_id from metadata (should be set during checkout)
    tenant_id = get_in(subscription_data, [:metadata, :tenant_id])

    if tenant_id do
      attrs = %{
        tenant_id: tenant_id,
        stripe_customer_id: subscription_data.customer,
        stripe_subscription_id: subscription_data.id,
        stripe_price_id: List.first(subscription_data.items.data).price.id,
        tier: extract_tier_from_metadata(subscription_data),
        status: String.to_existing_atom(subscription_data.status),
        current_period_start: DateTime.from_unix!(subscription_data.current_period_start),
        current_period_end: DateTime.from_unix!(subscription_data.current_period_end),
        trial_end: subscription_data.trial_end && DateTime.from_unix!(subscription_data.trial_end)
      }

      case Billing.create_subscription(attrs) do
        {:ok, subscription} ->
          Logger.info("Created subscription from Stripe data: #{subscription.id}")
          {:ok, subscription}

        {:error, changeset} ->
          Logger.error("Failed to create subscription: #{inspect(changeset.errors)}")
          {:error, changeset}
      end
    else
      Logger.error("Cannot create subscription - no tenant_id in metadata")
      {:error, :missing_tenant_id}
    end
  end

  defp extract_tier_from_metadata(subscription_data) do
    tier_string = get_in(subscription_data, [:metadata, :tier]) || "professional"

    case tier_string do
      "starter" -> :starter
      "professional" -> :professional
      "enterprise" -> :enterprise
      _ -> :professional
    end
  end
end
