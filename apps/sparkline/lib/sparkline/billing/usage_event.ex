defmodule Sparkline.Billing.UsageEvent do
  @moduledoc """
  Usage event tracking for billing and analytics.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "usage_events" do
    # analysis, api_call, enrichment, storage, etc.
    field :event_type, :string
    field :quantity, :integer, default: 1
    field :unit_cost, :decimal
    field :timestamp, :utc_datetime
    field :metadata, :map, default: %{}

    # Tracking information
    field :user_id, :binary_id
    field :api_key_id, :binary_id
    field :ip_address, :string
    field :user_agent, :string
    field :request_id, :string

    belongs_to :workspace, Sparkline.Workspace.Workspace
    belongs_to :subscription, Sparkline.Billing.Subscription

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @doc false
  def changeset(usage_event, attrs) do
    usage_event
    |> cast(attrs, [
      :workspace_id,
      :subscription_id,
      :event_type,
      :quantity,
      :unit_cost,
      :timestamp,
      :metadata,
      :user_id,
      :api_key_id,
      :ip_address,
      :user_agent,
      :request_id
    ])
    |> validate_required([:workspace_id, :event_type, :quantity, :timestamp])
    |> validate_number(:quantity, greater_than_or_equal_to: 0)
    |> validate_inclusion(:event_type, [
      "analysis",
      "api_call",
      "enrichment",
      "storage",
      "export",
      "webhook",
      "team_member"
    ])
    |> foreign_key_constraint(:workspace_id)
    |> foreign_key_constraint(:subscription_id)
  end
end
