defmodule PrismaticOsintCore.Schemas.ProvenanceAssertion do
  @moduledoc """
  Ecto schema for append-only provenance assertions (ADR-028 Provenance Spine).

  An assertion is a derived claim about an entity, backed by a raw evidence
  artifact. It mirrors the field semantics of
  `PrismaticStorageCore.Contracts.AssertionContract` (which cannot be a
  compile-time dependency of this app):

  - `artifact_hash` - lowercase 64-hex SHA-256 hash linking to the raw
    evidence. This is a link BY HASH, not a foreign key: the artifact may
    live in `provenance_artifacts` (OSINT path) or carry the `content_hash`
    of a `dd_fetch_records` row (DD path)
  - `subject_entity_ref` - reference to the entity the claim is about
  - `predicate` - the type of claim being made (contract: `claim`)
  - `object` - the claimed value as a JSON-safe map (contract: `value`)
  - `confidence` - 0.0-1.0 confidence score (contract bounds)
  - `extractor` - module + version that derived the claim
  - `extracted_at` - when the claim was derived (contract: `created_at`)

  ## Append-Only Doctrine

  Assertions are immutable derived evidence. The schema intentionally has no
  `updated_at` timestamp and the owning context
  (`PrismaticOsintCore.ProvenanceAssertions`) exposes no update or delete
  functions.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}

  @artifact_hash_format ~r/^[a-f0-9]{64}$/

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          artifact_hash: String.t(),
          subject_entity_ref: String.t(),
          predicate: String.t(),
          object: map(),
          confidence: float(),
          extractor: String.t(),
          extracted_at: DateTime.t(),
          inserted_at: DateTime.t() | nil
        }

  schema "provenance_assertions" do
    field(:artifact_hash, :string)
    field(:subject_entity_ref, :string)
    field(:predicate, :string)
    field(:object, :map)
    field(:confidence, :float)
    field(:extractor, :string)
    field(:extracted_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @required_fields [
    :artifact_hash,
    :subject_entity_ref,
    :predicate,
    :object,
    :confidence,
    :extractor,
    :extracted_at
  ]

  @doc """
  Changeset for creating a new provenance assertion.

  Mirrors the AssertionContract constraints:
  - `artifact_hash` must be a lowercase 64-character hex SHA-256 digest
  - `confidence` must be within 0.0..1.0 (inclusive)
  - all fields are required (assertions without provenance are meaningless)
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(assertion, attrs) do
    assertion
    |> cast(attrs, @required_fields)
    |> validate_required(@required_fields)
    |> validate_format(:artifact_hash, @artifact_hash_format,
      message: "must be a lowercase 64-character hex SHA-256 digest"
    )
    |> validate_number(:confidence,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> validate_length(:subject_entity_ref, min: 1, max: 512)
    |> validate_length(:predicate, min: 1, max: 255)
    |> validate_length(:extractor, min: 1, max: 255)
  end

  @doc """
  Returns the regex enforcing the lowercase 64-hex artifact hash format.
  """
  @spec artifact_hash_format() :: Regex.t()
  def artifact_hash_format, do: @artifact_hash_format
end
