defmodule Prismatic.Blackboard.Schemas.Snapshot do
  @moduledoc """
  Ecto schema for `blackboard_snapshots`. Materialized projections used
  to short-circuit board reads. Snapshot sequence corresponds to highest
  event sequence at the time of materialization.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  schema "blackboard_snapshots" do
    field :board_id, Ecto.UUID
    field :sequence, :integer
    field :entry_counts, :map, default: %{}
    field :active_conflicts, :integer, default: 0
    field :last_activity_at, :utc_datetime_usec
    field :health_score, :float, default: 1.0
    field :state, :map, default: %{}

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  def changeset(struct, attrs) do
    struct
    |> cast(attrs, [
      :board_id,
      :sequence,
      :entry_counts,
      :active_conflicts,
      :last_activity_at,
      :health_score,
      :state,
      :inserted_at
    ])
    |> validate_required([:board_id, :sequence])
    |> validate_number(:sequence, greater_than_or_equal_to: 0)
    |> validate_number(:health_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
  end
end
