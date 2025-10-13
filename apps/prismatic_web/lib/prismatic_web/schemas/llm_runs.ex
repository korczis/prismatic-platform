defmodule PrismaticWeb.Schemas.LlmRuns do
  @moduledoc """
  Schema for LLM Runs - execution records for chat sessions.

  A run tracks a complete chat session within a conversation, including
  status, timing, token usage, cost tracking, and error information.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.LlmConversations

  @type status :: :running | :completed | :failed | :cancelled
  @type t :: %__MODULE__{
          id: String.t(),
          conversation_id: String.t(),
          status: status(),
          started_at: DateTime.t(),
          finished_at: DateTime.t() | nil,
          total_tokens: integer(),
          total_cost: Decimal.t(),
          error_message: String.t() | nil,
          conversation: LlmConversations.t(),
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :conversation]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_runs" do
    field(:status, Ecto.Enum, values: [:running, :completed, :failed, :cancelled], default: :running)
    field(:started_at, :utc_datetime)
    field(:finished_at, :utc_datetime)
    field(:total_tokens, :integer, default: 0)
    field(:total_cost, :decimal, default: Decimal.new("0.0"))
    field(:error_message, :string)

    belongs_to(:conversation, LlmConversations)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a run.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(run, attrs) do
    run
    |> cast(attrs, [
      :conversation_id,
      :status,
      :started_at,
      :finished_at,
      :total_tokens,
      :total_cost,
      :error_message
    ])
    |> validate_required([:conversation_id, :started_at])
    |> validate_number(:total_tokens, greater_than_or_equal_to: 0)
    |> validate_number(:total_cost, greater_than_or_equal_to: 0)
    |> validate_length(:error_message, max: 5000)
    |> foreign_key_constraint(:conversation_id)
  end
end
