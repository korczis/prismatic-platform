defmodule PrismaticConversations.Conversation do
  @moduledoc """
  A canonical, provider-agnostic conversation: a container for a `Message` DAG.

  A `Conversation` never embeds provider-specific fields directly (mission
  principle: canonical schema must have zero `if provider == :chatgpt`
  branching outside `providers/*`). Anything provider-specific that doesn't
  map to a canonical field lives in `metadata` untouched, so it is never
  silently dropped even when unrecognized.

  The conversation itself is NOT the graph — its messages form the DAG
  (see `PrismaticConversations.Message` `parent_id`/`branch_path`).
  `Conversation` is the addressable container plus provider-identity
  fields needed for dedup (`provider_conversation_id` scoped to `source_id`).
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @states ~w(present not_observed deleted_confirmed unknown)

  schema "conversations_conversations" do
    field(:canonical_fingerprint, :string)
    field(:provider, :string)
    field(:provider_conversation_id, :string)
    field(:title, :string)
    field(:provider_created_at, :utc_datetime_usec)
    field(:provider_updated_at, :utc_datetime_usec)
    field(:first_observed_at, :utc_datetime_usec)
    field(:last_observed_at, :utc_datetime_usec)
    field(:state, :string, default: "present")
    field(:metadata, :map, default: %{})
    field(:raw_blob_sha256, :string)

    belongs_to(:source, PrismaticConversations.Source)
    belongs_to(:import_run, PrismaticConversations.ImportRun)
    has_many(:messages, PrismaticConversations.Message)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(provider source_id first_observed_at last_observed_at)a
  @optional_fields ~w(canonical_fingerprint provider_conversation_id title
                       provider_created_at provider_updated_at state metadata
                       raw_blob_sha256 import_run_id)a

  @doc """
  Changeset for creating/updating a conversation.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(conversation, attrs) do
    conversation
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:state, @states)
    |> foreign_key_constraint(:source_id)
    |> foreign_key_constraint(:import_run_id)
    |> unique_constraint([:source_id, :provider_conversation_id],
      name: :conversations_conversations_identity_idx
    )
  end

  @doc "Valid `state` values (mission §12 — missing != deleted)."
  @spec states() :: [String.t()]
  def states, do: @states
end
