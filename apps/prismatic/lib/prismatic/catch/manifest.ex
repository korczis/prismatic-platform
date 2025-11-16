defmodule Prismatic.Catch.Manifest do
  @moduledoc """
  Schema for export manifests.

  Manifests provide cryptographically signed audit trails:
  - Version tracking
  - Immutable evidence chain
  - Cryptographic signatures
  - Legal export packaging
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "catch_manifests" do
    field :version, :integer, default: 1
    # JSON manifest with evidence chain
    field :body, :map
    # Detached cryptographic signature
    field :signature, :string

    belongs_to :case, Prismatic.Catch.Case

    # Only inserted_at (no updates allowed for audit trail)
    timestamps(updated_at: false)
  end

  @doc """
  Changeset for creating manifests.

  Manifests are immutable once created (no updates).

  ## Required fields
  - case_id
  - version
  - body (manifest JSON)

  ## Optional fields
  - signature (cryptographic proof)
  """
  @spec changeset(term(), term()) :: term()
  def changeset(manifest, attrs) do
    manifest
    |> cast(attrs, [:version, :body, :signature, :case_id])
    |> validate_required([:version, :body, :case_id])
    |> validate_number(:version, greater_than: 0)
    |> foreign_key_constraint(:case_id)
  end
end
