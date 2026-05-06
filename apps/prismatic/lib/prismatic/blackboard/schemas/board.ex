defmodule Prismatic.Blackboard.Schemas.Board do
  @moduledoc """
  Ecto schema for `blackboard_boards`.

  Status enum: `open | resolved | archived`. Workspace enum: `dd | osint | decision | general`.
  Status and workspace are stored as strings in the DB; `Prismatic.Blackboard.Board` exposes
  the atom form via parsing helpers.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @valid_workspaces ~w(dd osint decision general)
  @valid_statuses ~w(open resolved archived)

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  schema "blackboard_boards" do
    field :name, :string
    field :workspace, :string, default: "general"
    field :case_id, :string
    field :status, :string, default: "open"
    field :metadata, :map, default: %{}
    field :last_event_sequence, :integer, default: 0
    field :last_activity_at, :utc_datetime_usec

    timestamps(type: :utc_datetime_usec)
  end

  def changeset(struct, attrs) do
    struct
    |> cast(attrs, [
      :name,
      :workspace,
      :case_id,
      :status,
      :metadata,
      :last_event_sequence,
      :last_activity_at
    ])
    |> validate_required([:name])
    |> validate_inclusion(:workspace, @valid_workspaces)
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_length(:name, min: 1, max: 200)
    |> validate_length(:case_id, max: 200)
  end

  def workspaces, do: @valid_workspaces
  def statuses, do: @valid_statuses
end
