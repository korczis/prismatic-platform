defmodule PrismaticWeb.Billing.WebhookEvent do
  @moduledoc """
  Webhook event schema for idempotent webhook processing.

  Tracks all incoming Stripe webhook events to ensure exactly-once processing
  semantics. Events are identified by their unique Stripe event ID.

  ## Status Values

  - `pending` - Event received but not yet processed
  - `processing` - Event currently being processed
  - `success` - Event processed successfully
  - `failed` - Event processing failed (error_message populated)
  - `ignored` - Event type not handled (logged for audit)

  ## Idempotence Guarantee

  The unique constraint on `stripe_event_id` ensures that duplicate webhook
  deliveries (which Stripe may send) are automatically rejected at the database
  level, providing strong idempotence guarantees.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @valid_statuses ~w(pending processing success failed ignored)

  schema "billing_webhook_events" do
    field(:stripe_event_id, :string)
    field(:event_type, :string)
    field(:processed_at, :utc_datetime)
    field(:processing_duration_ms, :integer)
    field(:status, :string)
    field(:error_message, :string)
    field(:metadata, :map, default: %{})

    timestamps()
  end

  @doc """
  Changeset for creating a new webhook event record.

  Required fields: stripe_event_id, event_type, status
  """
  @spec changeset(term(), term()) :: term()
  def changeset(webhook_event, attrs) do
    webhook_event
    |> cast(attrs, [
      :stripe_event_id,
      :event_type,
      :processed_at,
      :processing_duration_ms,
      :status,
      :error_message,
      :metadata
    ])
    |> validate_required([:stripe_event_id, :event_type, :status])
    |> validate_inclusion(:status, @valid_statuses)
    |> unique_constraint(:stripe_event_id)
  end

  @doc """
  Changeset for marking a webhook event as processing.
  """
  @spec processing_changeset(term()) :: term()
  def processing_changeset(webhook_event) do
    change(webhook_event, status: "processing", processed_at: DateTime.truncate(DateTime.utc_now(), :second))
  end

  @doc """
  Changeset for marking a webhook event as successfully processed.
  """
  @spec success_changeset(term(), term()) :: term()
  def success_changeset(webhook_event, duration_ms) do
    change(webhook_event,
      status: "success",
      processing_duration_ms: duration_ms,
      processed_at: DateTime.truncate(DateTime.utc_now(), :second)
    )
  end

  @doc """
  Changeset for marking a webhook event as failed.
  """
  @spec failed_changeset(term(), term(), term()) :: term()
  def failed_changeset(webhook_event, error_message, duration_ms) do
    change(webhook_event,
      status: "failed",
      error_message: error_message,
      processing_duration_ms: duration_ms,
      processed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    )
  end
end
