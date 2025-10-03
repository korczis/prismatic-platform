defmodule PrismaticWeb.Schemas.LlmConversations do
  @moduledoc """
  Schema for LLM Conversations - chat sessions with agents or societies.

  A conversation tracks a discussion session with one or more agents,
  including metadata and organizational tags.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.LlmAgents
  alias PrismaticWeb.Schemas.LlmSocieties
  alias PrismaticWeb.Schemas.LlmThreads

  @type status :: :active | :archived
  @type t :: %__MODULE__{
          id: String.t(),
          agent_id: String.t() | nil,
          society_id: String.t() | nil,
          title: String.t(),
          status: status(),
          tags: [String.t()],
          created_by: String.t() | nil,
          agent: LlmAgents.t() | nil,
          society: LlmSocieties.t() | nil,
          threads: [LlmThreads.t()],
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :agent, :society, :threads]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_conversations" do
    field(:title, :string)
    field(:status, Ecto.Enum, values: [:active, :archived], default: :active)
    field(:tags, {:array, :string}, default: [])
    field(:created_by, :string)

    belongs_to(:agent, LlmAgents)
    belongs_to(:society, LlmSocieties)
    has_many(:threads, LlmThreads, foreign_key: :conversation_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a conversation.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(conversation, attrs) do
    conversation
    |> cast(attrs, [:agent_id, :society_id, :title, :status, :tags, :created_by])
    |> validate_required([:title])
    |> validate_length(:title, min: 1, max: 255)
    |> validate_length(:created_by, max: 255)
    |> validate_agent_or_society()
    |> validate_tags()
    |> foreign_key_constraint(:agent_id)
    |> foreign_key_constraint(:society_id)
  end

  defp validate_agent_or_society(changeset) do
    agent_id = get_field(changeset, :agent_id)
    society_id = get_field(changeset, :society_id)

    case {agent_id, society_id} do
      {nil, nil} ->
        add_error(changeset, :base, "must belong to either an agent or a society")

      {agent_id, society_id} when not is_nil(agent_id) and not is_nil(society_id) ->
        add_error(changeset, :base, "cannot belong to both an agent and a society")

      _ ->
        changeset
    end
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
