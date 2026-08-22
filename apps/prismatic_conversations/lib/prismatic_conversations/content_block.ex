defmodule PrismaticConversations.ContentBlock do
  @moduledoc """
  One typed, ordered piece of a message's content.

  A message is never a bare string (mission §6): providers attach text,
  code, tool calls/results, images, citations, reasoning metadata, etc.
  Content the normalizer does not recognize is preserved as `kind: "unknown"`
  with the original provider payload intact in `data` — never dropped —
  so a future parser version can reinterpret it without a re-export.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @kinds ~w(text markdown code tool_call tool_result image audio file
            citation reasoning_metadata structured_data unknown)

  schema "conversations_content_blocks" do
    field(:kind, :string)
    field(:position, :integer)
    field(:text, :string)
    field(:data, :map, default: %{})
    field(:mime_type, :string)
    field(:attachment_sha256, :string)
    field(:metadata, :map, default: %{})

    belongs_to(:message, PrismaticConversations.Message)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(message_id kind position)a
  @optional_fields ~w(text data mime_type attachment_sha256 metadata)a

  @doc """
  Changeset for creating/updating a content block.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(block, attrs) do
    block
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:kind, @kinds)
    |> validate_number(:position, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:message_id)
  end

  @doc "Valid `kind` values."
  @spec kinds() :: [String.t()]
  def kinds, do: @kinds
end
