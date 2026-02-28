defmodule Sparkline.Billing.BillingAudit do
  @moduledoc """
  Comprehensive billing audit trail for compliance and forensics.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "billing_audits" do
    field :event_type, :string
    field :timestamp, :utc_datetime
    field :details, :map, default: %{}
    field :metadata, :map, default: %{}

    # Actor information
    field :user_id, :binary_id
    field :api_key_id, :binary_id
    field :system_initiated, :boolean, default: false

    belongs_to :workspace, Sparkline.Workspace.Workspace

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @doc false
  def changeset(audit, attrs) do
    audit
    |> cast(attrs, [
      :workspace_id,
      :event_type,
      :timestamp,
      :details,
      :metadata,
      :user_id,
      :api_key_id,
      :system_initiated
    ])
    |> validate_required([:workspace_id, :event_type, :timestamp])
    |> validate_inclusion(:event_type, [
      # Subscription events
      "subscription.created",
      "subscription.updated",
      "subscription.canceled",
      "subscription.reactivated",
      "subscription.trial_started",
      "subscription.trial_ended",
      # Payment events
      "payment.succeeded",
      "payment.failed",
      "payment.refunded",
      "payment.disputed",
      "payment_method.added",
      "payment_method.removed",
      "payment_method.default_changed",
      # Invoice events
      "invoice.created",
      "invoice.paid",
      "invoice.payment_failed",
      "invoice.voided",
      # Quota events
      "quota.exceeded",
      "quota.warning",
      "quota.reset",
      # Webhook events
      "webhook.received",
      "webhook.processed",
      "webhook.failed",
      # Admin events
      "credit.applied",
      "discount.applied",
      "manual_adjustment"
    ])
    |> foreign_key_constraint(:workspace_id)
  end
end
