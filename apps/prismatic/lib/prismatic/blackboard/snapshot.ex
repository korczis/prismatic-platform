defmodule Prismatic.Blackboard.Snapshot do
  @moduledoc """
  Domain struct for a materialized snapshot of a board.
  """

  alias Prismatic.Blackboard.Schemas

  @enforce_keys [:id, :board_id, :sequence]
  defstruct [
    :id,
    :board_id,
    :sequence,
    :entry_counts,
    :active_conflicts,
    :last_activity_at,
    :health_score,
    :state,
    :inserted_at
  ]

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          board_id: Ecto.UUID.t(),
          sequence: non_neg_integer(),
          entry_counts: map(),
          active_conflicts: non_neg_integer(),
          last_activity_at: DateTime.t() | nil,
          health_score: float(),
          state: map(),
          inserted_at: DateTime.t()
        }

  @spec from_schema(Schemas.Snapshot.t()) :: t()
  def from_schema(%Schemas.Snapshot{} = row) do
    %__MODULE__{
      id: row.id,
      board_id: row.board_id,
      sequence: row.sequence,
      entry_counts: row.entry_counts || %{},
      active_conflicts: row.active_conflicts || 0,
      last_activity_at: row.last_activity_at,
      health_score: row.health_score || 1.0,
      state: row.state || %{},
      inserted_at: row.inserted_at
    }
  end
end
