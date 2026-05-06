defmodule Prismatic.Blackboard.Schemas.Event do
  @moduledoc """
  Ecto schema for `blackboard_events`. Append-only — never UPDATE'd or DELETE'd
  outside of board cascade. Sequence is monotonic per board, enforced by
  unique constraint at DB level (`blackboard_events_sequence_unique`).
  """

  use Ecto.Schema

  import Ecto.Changeset

  @valid_types ~w(
    board_created entry_appended entry_updated entry_resolved
    conflict_detected conflict_resolved board_attached_to_case
    board_archived snapshot_created subscription_added
  )

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  schema "blackboard_events" do
    field :board_id, Ecto.UUID
    field :entry_id, Ecto.UUID
    field :type, :string
    field :payload, :map, default: %{}
    field :actor, :map, default: %{}
    field :idempotency_key, :string
    field :sequence, :integer

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  def changeset(struct, attrs) do
    struct
    |> cast(attrs, [
      :board_id,
      :entry_id,
      :type,
      :payload,
      :actor,
      :idempotency_key,
      :sequence,
      :inserted_at
    ])
    |> validate_required([:board_id, :type, :sequence])
    |> validate_inclusion(:type, @valid_types)
    |> validate_number(:sequence, greater_than: 0)
  end

  def types, do: @valid_types
end
