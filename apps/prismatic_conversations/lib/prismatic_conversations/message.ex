defmodule PrismaticConversations.Message do
  @moduledoc """
  A single node in a conversation's message DAG.

  Conversations are graphs, not arrays (mission §7): a message may have
  siblings (regenerated responses, edits) and the `parent_id` self-reference
  is the DAG edge. `branch_path` (materialized path, e.g. `"0.2.0"`) makes
  common queries — "the currently active branch", "all leaves" — cheap
  without a recursive CTE, while `parent_id` keeps the true graph structure
  intact for reconstruction.

  `PrismaticConversations.Conversation.linearize/2` walks this structure to
  produce a deterministic linear view for common UI/API consumption; the
  DAG itself is never collapsed at write time.

  A message's `content` is NOT a raw string — see `PrismaticConversations.ContentBlock`
  for the actual typed payload (a message has_many content blocks, in order).
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @roles ~w(user assistant system tool unknown)
  @statuses ~w(complete partial error unknown)

  schema "conversations_messages" do
    field(:provider_message_id, :string)
    field(:role, :string)
    field(:author, :string)
    field(:provider_created_at, :utc_datetime_usec)
    field(:provider_updated_at, :utc_datetime_usec)
    field(:sequence, :integer)
    field(:branch_path, :string)
    field(:is_active_branch, :boolean, default: true)
    field(:model, :string)
    field(:status, :string, default: "unknown")
    field(:content_fingerprint, :string)
    field(:raw_blob_sha256, :string)
    field(:metadata, :map, default: %{})

    belongs_to(:conversation, PrismaticConversations.Conversation)
    belongs_to(:parent, __MODULE__, foreign_key: :parent_id)

    has_many(:content_blocks, PrismaticConversations.ContentBlock, preload_order: [asc: :position])

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(conversation_id role)a
  @optional_fields ~w(provider_message_id author provider_created_at provider_updated_at
                       sequence branch_path is_active_branch model status
                       content_fingerprint raw_blob_sha256 metadata parent_id)a

  @doc """
  Changeset for creating/updating a message.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(message, attrs) do
    message
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:role, @roles)
    |> validate_inclusion(:status, @statuses)
    |> foreign_key_constraint(:conversation_id)
    |> foreign_key_constraint(:parent_id)
    |> unique_constraint([:conversation_id, :provider_message_id],
      name: :conversations_messages_identity_idx
    )
  end

  @doc "Valid `role` values."
  @spec roles() :: [String.t()]
  def roles, do: @roles

  @doc "Valid `status` values."
  @spec statuses() :: [String.t()]
  def statuses, do: @statuses
end
