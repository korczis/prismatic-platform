defmodule AiDrift.Core.Event do
  @moduledoc """
  Ecto schema for AI decision audit events stored in the events table.

  Used by `AiDrift.Storage.EventStore` for persisting decision audit trail
  events with automatic TTL management and partitioning support.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @timestamps_opts [type: :utc_datetime]

  schema "events" do
    field :tenant_id, Ecto.UUID
    field :decision_id, Ecto.UUID
    field :decision_type, :string
    field :timestamp, :utc_datetime
    field :ai_confidence, :float
    field :ai_recommendation, :string
    field :final_decision, :string
    field :features, :map
    field :raw_data, :map
    field :archived_at, :utc_datetime

    timestamps()
  end

  @required_fields [:tenant_id, :decision_id, :decision_type, :timestamp]
  @optional_fields [:ai_confidence, :ai_recommendation, :final_decision, :features, :raw_data, :archived_at]

  @doc """
  Creates a changeset for an event.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(event, attrs) do
    event
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:ai_confidence,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
  end
end
