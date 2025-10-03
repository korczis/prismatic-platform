defmodule PrismaticWeb.Schemas.LlmMemories do
  @moduledoc """
  Schema for LLM Memories - persistent memory storage for agents and conversations.

  Memories allow agents to retain information across conversations and sessions,
  implementing different memory strategies like short-term, long-term, vector, and episodic.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type scope :: :agent | :conversation | :thread
  @type kind :: :short | :long | :vector | :episodic
  @type t :: %__MODULE__{
          id: String.t(),
          scope: scope(),
          scope_id: String.t(),
          kind: kind(),
          content: String.t(),
          score: float() | nil,
          ttl: integer() | nil,
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_memories" do
    field(:scope, Ecto.Enum, values: [:agent, :conversation, :thread])
    field(:scope_id, :binary_id)
    field(:kind, Ecto.Enum, values: [:short, :long, :vector, :episodic])
    field(:content, :string)
    field(:score, :float)
    field(:ttl, :integer)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a memory.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(memory, attrs) do
    memory
    |> cast(attrs, [:scope, :scope_id, :kind, :content, :score, :ttl])
    |> validate_required([:scope, :scope_id, :kind, :content])
    |> validate_length(:content, min: 1, max: 10_000)
    |> validate_number(:score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:ttl, greater_than: 0)
    |> validate_scope_id_format()
  end

  defp validate_scope_id_format(changeset) do
    scope_id = get_field(changeset, :scope_id)

    case scope_id do
      nil ->
        changeset

      id when is_binary(id) ->
        case Ecto.UUID.cast(id) do
          {:ok, _} -> changeset
          :error -> add_error(changeset, :scope_id, "must be a valid UUID")
        end

      _ ->
        add_error(changeset, :scope_id, "must be a valid UUID")
    end
  end
end
