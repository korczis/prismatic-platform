defmodule PrismaticWeb.Schemas.LlmThreads do
  @moduledoc """
  Schema for LLM Threads - topical segments within conversations.

  A thread represents a focused discussion topic within a larger conversation,
  allowing for better organization and context management.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.LlmConversations
  alias PrismaticWeb.Schemas.LlmTurns

  @type t :: %__MODULE__{
          id: String.t(),
          conversation_id: String.t(),
          topic: String.t(),
          summary: String.t() | nil,
          conversation: LlmConversations.t(),
          turns: [LlmTurns.t()],
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :conversation, :turns]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_threads" do
    field(:topic, :string)
    field(:summary, :string)

    belongs_to(:conversation, LlmConversations)
    has_many(:turns, LlmTurns, foreign_key: :thread_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a thread.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(thread, attrs) do
    thread
    |> cast(attrs, [:conversation_id, :topic, :summary])
    |> validate_required([:conversation_id, :topic])
    |> validate_length(:topic, min: 1, max: 255)
    |> validate_length(:summary, max: 2000)
    |> foreign_key_constraint(:conversation_id)
  end

  @doc """
  Creates a changeset for a new LLM thread.
  """
  @spec create_changeset(map()) :: Ecto.Changeset.t()
  def create_changeset(attrs) do
    changeset(%__MODULE__{}, attrs)
  end
end
