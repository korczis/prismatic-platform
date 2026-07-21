defmodule Prismatic.Investigations.ReportManifest do
  @moduledoc """
  Immutable, signed export manifest for an `EpistemicReport`
  (ADR-028 Provenance Spine, Workstream 5).

  The manifest `body` carries the ordered chain-of-custody triples
  `{claim text, ir_result_id, artifact_hash}` plus the report content hash;
  the ED25519 `signature` covers the canonical JSON encoding of the body
  (recursively key-sorted), so verification survives a JSONB round-trip.

  Rows are append-only: the schema has no `updated_at` and
  `Prismatic.Investigations.ProvenanceManifests` exposes no update/delete
  functions.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias Prismatic.Investigations.EpistemicReport

  @sha256_hex ~r/^[a-f0-9]{64}$/

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "report_manifests" do
    belongs_to :report, EpistemicReport

    field :case_id, :binary_id
    field :version, :integer, default: 1
    field :body, :map
    field :report_content_hash, :string
    field :signature, :string
    field :public_key, :string
    field :algorithm, :string, default: "ed25519"
    field :signed_at, :utc_datetime_usec

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @required ~w(report_id case_id version body report_content_hash signature public_key algorithm signed_at)a

  @doc """
  Changeset for creating a manifest. Manifests are immutable once created.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(manifest, attrs) do
    manifest
    |> cast(attrs, @required)
    |> validate_required(@required)
    |> validate_number(:version, greater_than: 0)
    |> validate_format(:report_content_hash, @sha256_hex,
      message: "must be a lowercase SHA-256 hex digest"
    )
    |> foreign_key_constraint(:report_id)
  end
end
