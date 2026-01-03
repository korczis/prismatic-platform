defmodule Sparkline.Billing.Subscription do
  @moduledoc """
  Subscription schema for workspace billing.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @derive {Jason.Encoder, except: [:__meta__, :workspace, :usage_events, :invoices]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "subscriptions" do
    # Provider's subscription ID
    field :external_id, :string
    field :plan_id, :string
    # active, trialing, past_due, canceled, unpaid
    field :status, :string
    field :trial_ends_at, :utc_datetime
    field :current_period_start, :utc_datetime
    field :current_period_end, :utc_datetime
    field :canceled_at, :utc_datetime
    field :cancel_at_period_end, :boolean, default: false
    field :metadata, :map, default: %{}

    # Billing details
    field :amount, :decimal
    field :currency, :string, default: "USD"
    # month, year
    field :interval, :string
    field :interval_count, :integer, default: 1

    belongs_to :workspace, Sparkline.Workspace.Workspace
    has_many :usage_events, Sparkline.Billing.UsageEvent
    has_many :invoices, Sparkline.Billing.Invoice

    timestamps(type: :utc_datetime_usec)
  end

  @doc false
  def changeset(subscription, attrs) do
    subscription
    |> cast(attrs, [
      :workspace_id,
      :external_id,
      :plan_id,
      :status,
      :trial_ends_at,
      :current_period_start,
      :current_period_end,
      :canceled_at,
      :cancel_at_period_end,
      :metadata,
      :amount,
      :currency,
      :interval,
      :interval_count
    ])
    |> validate_required([:workspace_id, :plan_id, :status])
    |> validate_inclusion(:status, [
      "active",
      "trialing",
      "past_due",
      "canceled",
      "unpaid",
      "incomplete"
    ])
    |> validate_inclusion(:interval, ["month", "year"])
    |> validate_inclusion(:plan_id, ["free", "starter", "professional", "enterprise"])
    |> foreign_key_constraint(:workspace_id)
  end
end
