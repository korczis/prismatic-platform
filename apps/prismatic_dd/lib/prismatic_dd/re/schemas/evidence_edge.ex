defmodule PrismaticDd.RE.Schemas.EvidenceEdge do
  @moduledoc """
  Ecto schema for a typed edge in the evidence reasoning graph.

  Each edge connects two nodes (assumptions, observations, reports, etc.) by a
  reasoning relationship and carries a confidence and strength. Edges are the
  substrate for confidence propagation in the evidence graph (Phase 4).

  ## Edge type

  One of: `supports`, `contradicts`, `depends_on`, `influences`, `correlates`,
  `predicts`, `competes`, `derived_from`.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @edge_types [
    :supports,
    :contradicts,
    :depends_on,
    :influences,
    :correlates,
    :predicts,
    :competes,
    :derived_from
  ]

  schema "re_evidence_edges" do
    field(:from_node_id, :string)
    field(:to_node_id, :string)
    field(:edge_type, Ecto.Enum, values: @edge_types)
    field(:confidence, :float)
    field(:strength, :float)
    field(:evidence_ref, :map, default: %{})

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(from_node_id to_node_id edge_type)a
  @optional_fields ~w(confidence strength evidence_ref)a

  @doc """
  Changeset for creating or updating an evidence edge.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(edge, attrs) do
    edge
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:strength, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
  end

  @doc """
  Returns valid edge types.
  """
  @spec edge_types() :: [atom()]
  def edge_types, do: @edge_types
end
