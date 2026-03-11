defmodule PrismaticWeb.Billing.WebhookHandler do
  @moduledoc """
  Handles Stripe webhook events and delegates to specific event handlers.

  This module processes webhook events received from Stripe and routes them
  to appropriate handlers based on event type. It also handles event deduplication
  to prevent processing the same event multiple times.
  """

  alias PrismaticWeb.Billing
  alias PrismaticWeb.Billing.Subscription

  require Logger

  @doc """
  Handles a Stripe webhook event.

  Routes the event to the appropriate handler based on event type.
  Returns :ok on success or {:error, reason} on failure.
  """
  @spec handle_event(map()) :: :ok | {:error, term()}
  def handle_event(%{"type" => event_type, "id" => event_id} = event) do
    Logger.info("Processing Stripe webhook: #{event_type} (#{event_id})")

    # Check for duplicate event - prevents replay attacks and double processing
    case check_duplicate_event(event_id) do
      :ok ->
        process_event(event_type, event)

      {:error, :duplicate} ->
        {:error, :duplicate_event}
    end
  end

  @spec handle_event(term()) :: term()
  def handle_event(_event) do
    {:error, :invalid_event_format}
  end

  # Route event to specific handler
  defp process_event("customer.subscription.created", event), do: handle_subscription_created(event)
  defp process_event("customer.subscription.updated", event), do: handle_subscription_updated(event)
  defp process_event("customer.subscription.deleted", event), do: handle_subscription_deleted(event)
  defp process_event("invoice.payment_succeeded", event), do: handle_payment_succeeded(event)
  defp process_event("invoice.payment_failed", event), do: handle_payment_failed(event)
  defp process_event("customer.updated", event), do: handle_customer_updated(event)

  defp process_event(unknown_type, _event) do
    Logger.info("Unhandled webhook event type: #{unknown_type}")
    :ok
  end

  # Event Handlers - Full Implementations

  # Handles customer.subscription.created event.
  # Creates or updates local subscription record when a new subscription is created in Stripe.
  defp handle_subscription_created(%{"data" => %{"object" => stripe_subscription}}) do
    Logger.info("Handling subscription.created for #{stripe_subscription["id"]}")

    case Billing.get_subscription_by_stripe_id(stripe_subscription["id"]) do
      {:ok, subscription} ->
        # Update existing subscription
        update_subscription_from_stripe(subscription, stripe_subscription)

      {:error, :not_found} ->
        # Subscription doesn't exist locally - log warning
        Logger.warning("Received subscription.created webhook for unknown subscription: #{stripe_subscription["id"]}")

        :ok
    end
  rescue
    error ->
      Logger.error("Failed to handle subscription.created: #{classify_webhook_error(error)}")
      {:error, error}
  end

  # Handles customer.subscription.updated event.
  # Syncs subscription status, period dates, and trial information.
  defp handle_subscription_updated(%{"data" => %{"object" => stripe_subscription}}) do
    Logger.info("Handling subscription.updated for #{stripe_subscription["id"]}")

    case Billing.get_subscription_by_stripe_id(stripe_subscription["id"]) do
      {:ok, subscription} ->
        update_subscription_from_stripe(subscription, stripe_subscription)

      {:error, :not_found} ->
        Logger.warning("Received subscription.updated webhook for unknown subscription: #{stripe_subscription["id"]}")

        :ok
    end
  rescue
    error ->
      Logger.error("Failed to handle subscription.updated: #{classify_webhook_error(error)}")
      {:error, error}
  end

  # Handles customer.subscription.deleted event.
  # Marks subscription as canceled when deleted in Stripe.
  defp handle_subscription_deleted(%{"data" => %{"object" => stripe_subscription}}) do
    Logger.info("Handling subscription.deleted for #{stripe_subscription["id"]}")

    case Billing.get_subscription_by_stripe_id(stripe_subscription["id"]) do
      {:ok, subscription} ->
        Billing.update_subscription(subscription, %{
          status: "canceled",
          canceled_at: DateTime.truncate(DateTime.utc_now(), :second)
        })

        Logger.info("Subscription #{subscription.id} marked as canceled")
        :ok

      {:error, :not_found} ->
        Logger.warning("Received subscription.deleted webhook for unknown subscription: #{stripe_subscription["id"]}")

        :ok
    end
  rescue
    error ->
      Logger.error("Failed to handle subscription.deleted: #{classify_webhook_error(error)}")
      {:error, error}
  end

  # Handles invoice.payment_succeeded event.
  # Records successful payment and updates subscription status if needed.
  defp handle_payment_succeeded(%{"data" => %{"object" => invoice}}) do
    Logger.info("Handling payment_succeeded for invoice #{invoice["id"]}")

    # Create payment event record
    Billing.create_payment_event(%{
      stripe_event_id: invoice["id"],
      stripe_customer_id: invoice["customer"],
      stripe_invoice_id: invoice["id"],
      amount_cents: invoice["amount_paid"],
      currency: invoice["currency"],
      status: "succeeded",
      event_type: "invoice.payment_succeeded",
      metadata: %{
        subscription_id: invoice["subscription"],
        payment_intent: invoice["payment_intent"]
      }
    })

    # If subscription exists, ensure it's marked as active
    if invoice["subscription"] do
      case Billing.get_subscription_by_stripe_id(invoice["subscription"]) do
        {:ok, subscription} ->
          if subscription.status != "active" do
            Billing.update_subscription(subscription, %{status: "active"})
            Logger.info("Subscription #{subscription.id} status updated to active")
          end

          :ok

        {:error, :not_found} ->
          Logger.debug("No local subscription found for #{invoice["subscription"]}")
          :ok
      end
    end

    :ok
  rescue
    error ->
      Logger.error("Failed to handle payment_succeeded: #{classify_webhook_error(error)}")
      {:error, error}
  end

  # Handles invoice.payment_failed event.
  # Records failed payment, updates subscription status, and creates access revocation if needed.
  defp handle_payment_failed(%{"data" => %{"object" => invoice}}) do
    Logger.warning("Handling payment_failed for invoice #{invoice["id"]}")

    # Create payment event record
    Billing.create_payment_event(%{
      stripe_event_id: invoice["id"],
      stripe_customer_id: invoice["customer"],
      stripe_invoice_id: invoice["id"],
      amount_cents: invoice["amount_due"],
      currency: invoice["currency"],
      status: "failed",
      event_type: "invoice.payment_failed",
      metadata: %{
        subscription_id: invoice["subscription"],
        payment_intent: invoice["payment_intent"],
        attempt_count: invoice["attempt_count"]
      }
    })

    # Update subscription status to past_due
    if invoice["subscription"] do
      case Billing.get_subscription_by_stripe_id(invoice["subscription"]) do
        {:ok, subscription} ->
          Billing.update_subscription(subscription, %{status: "past_due"})

          # Create access revocation record
          Billing.create_access_revocation(%{
            user_id: subscription.user_id,
            subscription_id: subscription.id,
            reason: "payment_failed",
            revoked_at: DateTime.truncate(DateTime.utc_now(), :second)
          })

          Logger.warning("Subscription #{subscription.id} marked as past_due and access revoked")
          :ok

        {:error, :not_found} ->
          Logger.debug("No local subscription found for #{invoice["subscription"]}")
          :ok
      end
    end

    :ok
  rescue
    error ->
      Logger.error("Failed to handle payment_failed: #{classify_webhook_error(error)}")
      {:error, error}
  end

  # Handles customer.updated event.
  # Syncs customer information changes from Stripe.
  defp handle_customer_updated(%{"data" => %{"object" => customer}}) do
    Logger.info("Handling customer.updated for #{customer["id"]}")

    # Find subscriptions by customer ID and update metadata if needed
    case Billing.get_subscription_by_customer_id(customer["id"]) do
      {:ok, subscription} ->
        # Update subscription metadata with customer changes
        updated_metadata =
          Map.merge(subscription.metadata || %{}, %{
            "customer_email" => customer["email"],
            "customer_name" => customer["name"]
          })

        Billing.update_subscription(subscription, %{
          metadata: updated_metadata
        })

        Logger.info("Subscription #{subscription.id} metadata updated with customer info")
        :ok

      {:error, :not_found} ->
        Logger.debug("No local subscription found for customer #{customer["id"]}")
        :ok
    end
  rescue
    error ->
      Logger.error("Failed to handle customer.updated: #{classify_webhook_error(error)}")
      {:error, error}
  end

  # Helper function to update subscription from Stripe data
  defp update_subscription_from_stripe(%Subscription{} = subscription, stripe_subscription) do
    updates = %{
      status: stripe_subscription["status"],
      current_period_start: DateTime.from_unix!(stripe_subscription["current_period_start"]),
      current_period_end: DateTime.from_unix!(stripe_subscription["current_period_end"])
    }

    updates =
      if stripe_subscription["trial_start"] do
        Map.put(updates, :trial_start, DateTime.from_unix!(stripe_subscription["trial_start"]))
      else
        updates
      end

    updates =
      if stripe_subscription["trial_end"] do
        Map.put(updates, :trial_end, DateTime.from_unix!(stripe_subscription["trial_end"]))
      else
        updates
      end

    updates =
      if stripe_subscription["canceled_at"] do
        updates
        |> Map.put(:canceled_at, DateTime.from_unix!(stripe_subscription["canceled_at"]))
        |> Map.put(:cancel_at_period_end, stripe_subscription["cancel_at_period_end"])
      else
        updates
      end

    case Billing.update_subscription(subscription, updates) do
      {:ok, _updated} ->
        Logger.info("Subscription #{subscription.id} synced from Stripe")
        :ok

      {:error, changeset} ->
        Logger.error("Failed to update subscription: #{classify_webhook_error(changeset)}")
        {:error, changeset}
    end
  end

  # Check if event has already been processed.
  # Uses payment_events table to track processed webhook events.
  # Returns :ok if event is new, {:error, :duplicate} if already processed.
  @spec check_duplicate_event(String.t()) :: :ok | {:error, :duplicate}
  defp check_duplicate_event(event_id) do
    import Ecto.Query

    alias PrismaticWeb.Billing.PaymentEvent
    alias PrismaticWeb.Repo

    # Check if we've already processed this event ID
    case Repo.one(
           from(e in PaymentEvent,
             where: e.stripe_event_id == ^event_id,
             select: count(e.id)
           )
         ) do
      0 ->
        # Event is new
        :ok

      count when count > 0 ->
        # Event already processed
        Logger.info("Duplicate webhook event detected: #{event_id} (processed #{count} time(s))")
        {:error, :duplicate}
    end
  end

  defp classify_webhook_error(%Ecto.Changeset{}), do: "changeset_validation_error"
  defp classify_webhook_error(%{__exception__: true} = e), do: e.__struct__ |> Module.split() |> List.last()
  defp classify_webhook_error(:not_found), do: "not_found"
  defp classify_webhook_error(:duplicate_event), do: "duplicate_event"
  defp classify_webhook_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_webhook_error(_), do: "webhook_processing_error"
end
