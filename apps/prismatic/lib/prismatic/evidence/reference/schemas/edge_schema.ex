defmodule Prismatic.Evidence.Reference.Schemas.EdgeSchema do
  @moduledoc """
  Ecto schema for `reference_edges` — a typed, directed edge between two
  `NodeSchema` rows, carrying its own inverse type per
  `Prismatic.Evidence.Reference.EdgeType`.

  Rows are authored on the forward direction only; the inverse is derived
  at read time by the resolver (querying `target_id` for `incoming/1`), not
  stored as a second row — that's what keeps backlinks from drifting out of
  sync with the edge that produced them.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Prismatic.Evidence.Reference.EdgeType
  alias Prismatic.Evidence.Reference.Schemas.NodeSchema

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime_usec]

  @statuses ~w(active unresolved external superseded)a

  schema "reference_edges" do
    field :edge_type, Ecto.Enum, values: EdgeType.all_types()
    field :inverse_edge_type, Ecto.Enum, values: EdgeType.all_relationship_atoms()
    field :direction, :string, default: "forward"
    field :status, Ecto.Enum, values: @statuses, default: :active
    field :label, :string
    field :description, :string
    field :scope, :string, default: "global"
    field :confidence, :float, default: 1.0
    field :provenance, :map, default: %{}
    field :metadata, :map, default: %{}
    field :valid_from, :utc_datetime_usec
    field :valid_to, :utc_datetime_usec
    field :created_by, :string
    field :source_commit, :string
    field :target_commit, :string

    belongs_to :source, NodeSchema
    belongs_to :target, NodeSchema

    timestamps()
  end

  @required [:edge_type, :source_id, :target_id]
  @optional [
    :inverse_edge_type,
    :direction,
    :status,
    :label,
    :description,
    :scope,
    :confidence,
    :provenance,
    :metadata,
    :valid_from,
    :valid_to,
    :created_by,
    :source_commit,
    :target_commit
  ]

  def changeset(edge, attrs) do
    edge
    |> cast(attrs, @required ++ @optional)
    |> validate_required(@required)
    |> validate_edge_type()
    |> derive_inverse_type()
    |> foreign_key_constraint(:source_id)
    |> foreign_key_constraint(:target_id)
    |> unique_constraint([:source_id, :target_id, :edge_type],
      name: :reference_edges_unique_canonical_edge
    )
  end

  defp validate_edge_type(changeset) do
    case get_field(changeset, :edge_type) do
      nil ->
        changeset

      type ->
        if EdgeType.valid_type?(type),
          do: changeset,
          else: add_error(changeset, :edge_type, "unregistered edge type")
    end
  end

  defp derive_inverse_type(changeset) do
    case get_field(changeset, :edge_type) do
      nil -> changeset
      type -> put_change(changeset, :inverse_edge_type, EdgeType.inverse(type))
    end
  end
end
