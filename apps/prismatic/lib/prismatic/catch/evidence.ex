defmodule Prismatic.Catch.Evidence do
  @moduledoc """
  Schema for case evidence.

  Evidence represents collected data for investigation:
  - Types: text, url, image, file
  - Encrypted file storage (S3 ciphertext)
  - SHA256 hashing for integrity
  - Extracted text for searchability
  - JSONB metadata for flexibility
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @types [:text, :url, :image, :file]

  schema "catch_evidence" do
    field :type, Ecto.Enum, values: @types
    field :source_url, :string
    # S3 key (stores ciphertext)
    field :file_key, :string
    # Hash of original file (before encryption)
    field :sha256, :string
    # {filename, size, mime, client_ts, etc.}
    field :meta, :map
    # OCR/URL fetch result
    field :extracted_text, :string
    # Soft delete support (PLAT-2028)
    field :deleted_at, :utc_datetime_usec
    field :status, Ecto.Enum, values: [:active, :deleted, :archived], default: :active

    belongs_to :case, Prismatic.Catch.Case

    timestamps()
  end

  @doc """
  Changeset for creating/updating evidence.

  ## Required fields
  - type
  - case_id

  ## Optional fields
  - source_url (for type: :url)
  - file_key (for type: :image, :file)
  - sha256 (integrity check)
  - meta (arbitrary metadata map)
  - extracted_text (populated by background job)
  """
  @spec changeset(term(), term()) :: term()
  def changeset(evidence, attrs) do
    evidence
    |> cast(attrs, [
      :type,
      :source_url,
      :file_key,
      :sha256,
      :meta,
      :extracted_text,
      :case_id,
      :deleted_at,
      :status
    ])
    |> validate_required([:type, :case_id])
    |> validate_inclusion(:type, @types)
    |> validate_inclusion(:status, [:active, :deleted, :archived])
    |> validate_length(:source_url, max: 2048)
    |> validate_length(:file_key, max: 1024)
    |> validate_length(:sha256, is: 64)
    |> validate_length(:extracted_text, max: 100_000)
    |> foreign_key_constraint(:case_id)
  end
end
