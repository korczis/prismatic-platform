defmodule PrismaticConversations.Attachment do
  @moduledoc """
  Metadata for a file attached to a message.

  The binary payload (when the export includes it) is deduplicated at the
  `RawBlob`/`RawStore` layer only — it lives once on disk keyed by content
  hash regardless of how many `Attachment` rows reference it via
  `raw_blob_sha256`. `Attachment` itself is *not* deduplicated: it is
  legitimately one-row-per-(message, provider-reported file), and multiple
  attachments (in the same or different messages/conversations) may
  reference the identical `raw_blob_sha256` with no uniqueness constraint —
  that's expected, not a gap, since the same file can genuinely be attached
  more than once by the provider.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @availabilities ~w(available unavailable_not_exported unavailable_expired unknown)

  schema "conversations_attachments" do
    field(:raw_blob_sha256, :string)
    field(:mime_type, :string)
    field(:byte_size, :integer)
    field(:original_filename, :string)
    field(:provider_asset_id, :string)
    field(:availability, :string, default: "unknown")
    field(:metadata, :map, default: %{})

    belongs_to(:message, PrismaticConversations.Message)
    belongs_to(:conversation, PrismaticConversations.Conversation)
    belongs_to(:import_run, PrismaticConversations.ImportRun)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(conversation_id availability)a
  @optional_fields ~w(message_id raw_blob_sha256 mime_type byte_size original_filename
                       provider_asset_id metadata import_run_id)a

  @doc """
  Changeset for creating/updating an attachment.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(attachment, attrs) do
    attachment
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:availability, @availabilities)
    |> foreign_key_constraint(:message_id)
    |> foreign_key_constraint(:conversation_id)
    |> foreign_key_constraint(:import_run_id)
  end

  @doc "Valid `availability` values."
  @spec availabilities() :: [String.t()]
  def availabilities, do: @availabilities
end
