defmodule PrismaticOsintCore.Schemas.ProvenanceArtifact do
  @moduledoc """
  Ecto schema for append-only provenance artifacts (ADR-028 Provenance Spine).

  A provenance artifact is the content-addressable record of a raw tool
  response. It mirrors the field semantics of
  `PrismaticStorageCore.Contracts.ArtifactContract` (which cannot be a
  compile-time dependency of this app):

  - `content_hash` - lowercase 64-hex SHA-256 of the canonicalized raw payload
  - `raw_data` - the raw payload itself (JSONB; normalized string-keyed map)
  - `raw_headers` - optional HTTP response headers captured with the payload
  - `http_status` - optional HTTP status code of the originating request
  - `source_url` - optional URL the payload was fetched from
  - `request_fingerprint` - stable hash of the request parameters (16-64 hex)
  - `source_id` - identifier of the producing source (e.g. tool slug)
  - `entity_ref` - optional reference to the investigated entity
  - `fetched_at` - when the payload was obtained

  ## Append-Only Doctrine

  Artifacts are immutable evidence. The schema intentionally has no
  `updated_at` timestamp and the owning context
  (`PrismaticOsintCore.ProvenanceArtifacts`) exposes no update or delete
  functions.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}

  @content_hash_format ~r/^[a-f0-9]{64}$/

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          content_hash: String.t(),
          raw_data: map(),
          raw_headers: map() | nil,
          http_status: integer() | nil,
          source_url: String.t() | nil,
          request_fingerprint: String.t(),
          source_id: String.t(),
          entity_ref: String.t() | nil,
          fetched_at: DateTime.t(),
          inserted_at: DateTime.t() | nil
        }

  schema "provenance_artifacts" do
    field(:content_hash, :string)
    field(:raw_data, :map)
    field(:raw_headers, :map)
    field(:http_status, :integer)
    field(:source_url, :string)
    field(:request_fingerprint, :string)
    field(:source_id, :string)
    field(:entity_ref, :string)
    field(:fetched_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @required_fields [:content_hash, :raw_data, :request_fingerprint, :source_id, :fetched_at]
  @optional_fields [:raw_headers, :http_status, :source_url, :entity_ref]

  @doc """
  Changeset for creating a new provenance artifact.

  Mirrors the ArtifactContract constraints:
  - `content_hash` must be a lowercase 64-character hex SHA-256 digest
  - `request_fingerprint` must be 16-64 characters long
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(artifact, attrs) do
    artifact
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_format(:content_hash, @content_hash_format,
      message: "must be a lowercase 64-character hex SHA-256 digest"
    )
    |> validate_length(:request_fingerprint, min: 16, max: 64)
    |> validate_number(:http_status,
      greater_than_or_equal_to: 100,
      less_than_or_equal_to: 599
    )
    |> unique_constraint(:content_hash)
  end

  @doc """
  Returns the regex enforcing the lowercase 64-hex content hash format.
  """
  @spec content_hash_format() :: Regex.t()
  def content_hash_format, do: @content_hash_format
end
