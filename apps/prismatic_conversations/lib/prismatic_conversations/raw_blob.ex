defmodule PrismaticConversations.RawBlob do
  @moduledoc """
  Metadata for one immutable, content-addressed raw evidence blob.

  A blob is never mutated or deleted by normal pipeline operation. Its
  `sha256` is both its identity and its on-disk locator
  (`<data_root>/blobs/sha256/<aa>/<bb>/<sha256>`, resolved by
  `PrismaticConversations.Storage.RawStore`). Canonical and derived records
  reference blobs by hash through `ProvenanceRef`, never by copying content.

  Deliberately NOT an append-only log of every raw payload: a `RawBlob` row
  is deduplicated by `sha256` — the same file imported from two different
  exports (or the same export imported twice) is stored once, referenced
  by both `ImportRun`s via `RawBlobReference` (see `raw_blob_reference.ex`).
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:sha256, :string, autogenerate: false}

  @type t :: %__MODULE__{}

  schema "conversations_raw_blobs" do
    field(:byte_size, :integer)
    field(:mime_type, :string)
    field(:first_import_run_id, Ecto.UUID)
    field(:metadata, :map, default: %{})

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @required_fields ~w(sha256 byte_size)a
  @optional_fields ~w(mime_type first_import_run_id metadata)a

  @doc """
  Changeset for creating a raw blob record. Blobs are immutable — there is
  no update changeset; re-importing the same content is a no-op insert
  guarded by the primary key.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(blob, attrs) do
    blob
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_format(:sha256, ~r/^[a-f0-9]{64}$/, message: "must be a lowercase hex sha256")
    |> validate_number(:byte_size, greater_than_or_equal_to: 0)
  end

  @doc """
  Computes the sha256 hex digest of binary content — the blob's identity.
  """
  @spec compute_sha256(binary()) :: String.t()
  def compute_sha256(content) when is_binary(content) do
    :sha256 |> :crypto.hash(content) |> Base.encode16(case: :lower)
  end

  @doc """
  Resolves the sharded relative path for a sha256 digest: `sha256/<aa>/<bb>/<hash>`.
  Mirrors typical content-addressed store layout (git objects, IPFS blockstores)
  to avoid a flat directory with millions of entries.
  """
  @spec relative_path(String.t()) :: String.t()
  def relative_path(<<a::binary-size(2), b::binary-size(2), _::binary>> = sha256) do
    Path.join(["sha256", a, b, sha256])
  end
end
