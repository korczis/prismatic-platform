defmodule Prismatic.Evidence.Reference.Schemas.NodeSchema do
  @moduledoc """
  Ecto schema for `reference_nodes` — a referenceable platform entity
  (document, module, route, command, agent, workflow, policy, test, issue,
  decision, ...). See `Prismatic.Evidence.Reference.Node` for the public API.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime_usec]

  @kinds ~w(
    document module route command agent workflow policy test issue decision
    section source_file application evidence_item dataset external_source
  )a

  @statuses ~w(active deprecated superseded unresolved external)a

  schema "reference_nodes" do
    field :canonical_id, :string
    field :kind, Ecto.Enum, values: @kinds
    field :title, :string
    field :summary, :string
    field :scope, :string, default: "global"
    field :owner, :string
    field :status, Ecto.Enum, values: @statuses, default: :active
    field :version, :integer, default: 1
    field :source_path, :string
    field :content_hash, :string
    field :metadata, :map, default: %{}
    field :provenance, :map, default: %{}

    timestamps()
  end

  @required [:canonical_id, :kind, :title]
  @optional [
    :summary,
    :scope,
    :owner,
    :status,
    :version,
    :source_path,
    :content_hash,
    :metadata,
    :provenance
  ]

  def changeset(node, attrs) do
    node
    |> cast(attrs, @required ++ @optional)
    |> validate_required(@required)
    |> validate_length(:canonical_id, min: 1, max: 512)
    |> unique_constraint(:canonical_id)
  end

  def kinds, do: @kinds
  def statuses, do: @statuses

  @doc """
  Safely parses a user-supplied string into a registered `kind` atom, or
  `nil` if it doesn't match one. Deliberately not
  `String.to_existing_atom/1` — see
  `Prismatic.Evidence.Reference.EdgeType.from_string/1` for why: atom
  existence in a freshly started process depends on module-load order,
  not on whether the kind is registered.
  """
  @spec kind_from_string(String.t()) :: atom() | nil
  def kind_from_string(s) when is_binary(s) do
    Enum.find(@kinds, fn k -> Atom.to_string(k) == s end)
  end
end
