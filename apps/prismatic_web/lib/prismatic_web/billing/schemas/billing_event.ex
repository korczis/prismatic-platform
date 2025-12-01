defmodule PrismaticWeb.Billing.Schemas.BillingEvent do
  @moduledoc """
  Billing event schema for tracking subscription lifecycle events.

  Captures all Stripe webhook events related to billing, subscriptions,
  payments, and customer interactions for audit trail and analytics.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Billing.Subscription
  alias PrismaticWeb.Tenants.Tenant

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @event_types [
    # Subscription events
    :subscription_created,
    :subscription_updated,
    :subscription_deleted,
    :subscription_trial_will_end,
    :subscription_paused,
    :subscription_resumed,
    # Payment events
    :payment_succeeded,
    :payment_failed,
    :payment_action_required,
    :payment_method_attached,
    :payment_method_detached,
    # Invoice events
    :invoice_created,
    :invoice_finalized,
    :invoice_paid,
    :invoice_payment_failed,
    :invoice_voided,
    # Customer events
    :customer_created,
    :customer_updated,
    :customer_deleted,
    # Checkout events
    :checkout_session_completed,
    :checkout_session_expired,
    # Usage events
    :usage_recorded,
    :usage_threshold_exceeded
  ]

  schema "billing_events" do
    belongs_to(:tenant, Tenant)
    belongs_to(:subscription, Subscription)

    # Event identification
    field(:stripe_event_id, :string)
    field(:event_type, Ecto.Enum, values: @event_types)
    field(:stripe_event_type, :string)

    # Event data
    field(:event_data, :map)
    field(:stripe_api_version, :string)

    # Processing status
    field(:processed, :boolean, default: false)
    field(:processed_at, :utc_datetime)
    field(:processing_error, :string)
    field(:processing_attempts, :integer, default: 0)
    field(:max_processing_attempts, :integer, default: 3)

    # Metadata
    field(:metadata, :map, default: %{})

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating a billing event.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(event, attrs) do
    event
    |> cast(attrs, [
      :tenant_id,
      :subscription_id,
      :stripe_event_id,
      :event_type,
      :stripe_event_type,
      :event_data,
      :stripe_api_version,
      :processed,
      :processed_at,
      :processing_error,
      :processing_attempts,
      :max_processing_attempts,
      :metadata
    ])
    |> validate_required([
      :stripe_event_id,
      :event_type,
      :stripe_event_type,
      :event_data
    ])
    |> validate_inclusion(:event_type, @event_types)
    |> validate_number(:processing_attempts, greater_than_or_equal_to: 0)
    |> validate_number(:max_processing_attempts, greater_than: 0)
    |> unique_constraint(:stripe_event_id)
  end

  @doc """
  Marks event as successfully processed.
  """
  @spec mark_processed(term()) :: term()
  def mark_processed(event) do
    event
    |> change()
    |> put_change(:processed, true)
    |> put_change(:processed_at, DateTime.truncate(DateTime.utc_now(), :second))
  end

  @doc """
  Records processing error and increments attempt counter.
  """
  @spec record_error(term(), term()) :: term()
  def record_error(event, error_message) do
    event
    |> change()
    |> put_change(:processing_error, error_message)
    |> put_change(:processing_attempts, event.processing_attempts + 1)
  end

  @doc """
  Checks if event has exceeded max processing attempts.
  """
  def max_attempts_exceeded?(%__MODULE__{} = event) do
    event.processing_attempts >= event.max_processing_attempts
  end

  @doc """
  Maps Stripe event type string to our internal event type enum.
  """
  @spec map_stripe_event_type(term()) :: term()
  def map_stripe_event_type(stripe_type) do
    case stripe_type do
      "customer.subscription.created" -> :subscription_created
      "customer.subscription.updated" -> :subscription_updated
      "customer.subscription.deleted" -> :subscription_deleted
      "customer.subscription.trial_will_end" -> :subscription_trial_will_end
      "customer.subscription.paused" -> :subscription_paused
      "customer.subscription.resumed" -> :subscription_resumed
      "payment_intent.succeeded" -> :payment_succeeded
      "payment_intent.payment_failed" -> :payment_failed
      "payment_intent.requires_action" -> :payment_action_required
      "payment_method.attached" -> :payment_method_attached
      "payment_method.detached" -> :payment_method_detached
      "invoice.created" -> :invoice_created
      "invoice.finalized" -> :invoice_finalized
      "invoice.paid" -> :invoice_paid
      "invoice.payment_failed" -> :invoice_payment_failed
      "invoice.voided" -> :invoice_voided
      "customer.created" -> :customer_created
      "customer.updated" -> :customer_updated
      "customer.deleted" -> :customer_deleted
      "checkout.session.completed" -> :checkout_session_completed
      "checkout.session.expired" -> :checkout_session_expired
      _ -> nil
    end
  end
end
