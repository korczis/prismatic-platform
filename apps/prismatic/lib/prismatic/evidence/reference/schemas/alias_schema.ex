defmodule Prismatic.Evidence.Reference.Schemas.AliasSchema do
  @moduledoc """
  Ecto schema for `reference_aliases` — alternate identifiers that resolve
  to a canonical `NodeSchema`. Unique per `(alias, scope)`: an alias cannot
  resolve to two different active nodes in the same scope.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Prismatic.Evidence.Reference.Schemas.NodeSchema

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime_usec]

  schema "reference_aliases" do
    field :alias, :string
    field :scope, :string, default: "global"
    belongs_to :node, NodeSchema

    timestamps()
  end

  @required [:alias, :node_id]
  @optional [:scope]

  def changeset(alias_record, attrs) do
    alias_record
    |> cast(attrs, @required ++ @optional)
    |> validate_required(@required)
    |> unique_constraint([:alias, :scope])
    |> foreign_key_constraint(:node_id)
  end
end
