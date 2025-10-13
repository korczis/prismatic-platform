defmodule PrismaticWeb.Schemas.LlmConversations do
  @moduledoc """
  Schema for LLM Conversations - chat sessions with agents.

  A conversation tracks a discussion session with an agent (referenced by agent_ref),
  including metadata and organizational tags.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.LlmThreads

  @type status :: :active | :archived
  @type t :: %__MODULE__{
          id: String.t(),
          agent_ref: String.t(),
          title: String.t(),
          status: status(),
          tags: [String.t()],
          created_by: String.t() | nil,
          threads: [LlmThreads.t()],
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :threads]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_conversations" do
    field(:agent_ref, :string)
    field(:title, :string)
    field(:status, Ecto.Enum, values: [:active, :archived], default: :active)
    field(:tags, {:array, :string}, default: [])
    field(:created_by, :string)

    has_many(:threads, LlmThreads, foreign_key: :conversation_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a conversation.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(conversation, attrs) do
    conversation
    |> cast(attrs, [:agent_ref, :title, :status, :tags, :created_by])
    |> validate_required([:agent_ref, :title])
    |> validate_length(:agent_ref, min: 1, max: 255)
    |> validate_length(:title, min: 1, max: 255)
    |> validate_length(:created_by, max: 255)
    |> validate_tags()
  end

  defp validate_tags(changeset) do
    validate_change(changeset, :tags, fn :tags, tags ->
      case tags do
        tags when is_list(tags) ->
          invalid_tags =
            Enum.reject(
              tags,
              &(is_binary(&1) and String.length(&1) > 0 and String.length(&1) <= 50)
            )

          if Enum.empty?(invalid_tags) do
            []
          else
            [tags: "contains invalid tags"]
          end

        _ ->
          [tags: "must be a list"]
      end
    end)
  end
end
