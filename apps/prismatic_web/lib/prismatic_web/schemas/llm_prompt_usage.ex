defmodule PrismaticWeb.Schemas.LlmPromptUsage do
  @moduledoc """
  Schema for LLM Prompt Usage tracking.

  Tracks every usage of a prompt template, including:
  - Which prompt and conversation it was used in
  - The rendered prompt after variable substitution
  - Performance metrics (tokens, response time, cost)
  - Success/failure status and error messages
  - User feedback and ratings

  This enables comprehensive analytics on prompt effectiveness,
  cost tracking, and continuous improvement of prompt templates.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.LlmAgents
  alias PrismaticWeb.Schemas.LlmConversations
  alias PrismaticWeb.Schemas.LlmPrompts
  alias PrismaticWeb.Schemas.LlmTurns

  @type t :: %__MODULE__{
          id: String.t(),
          prompt_id: String.t() | nil,
          conversation_id: String.t() | nil,
          turn_id: String.t() | nil,
          agent_id: String.t() | nil,
          agent_name: String.t() | nil,
          context: map() | nil,
          rendered_prompt: String.t() | nil,
          tokens_used: integer() | nil,
          response_time_ms: integer() | nil,
          success: boolean(),
          error_message: String.t() | nil,
          cost: Decimal.t() | nil,
          rating: integer() | nil,
          feedback: String.t() | nil,
          prompt: LlmPrompts.t() | nil,
          conversation: LlmConversations.t() | nil,
          turn: LlmTurns.t() | nil,
          agent: LlmAgents.t() | nil,
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :prompt, :conversation, :turn, :agent]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_prompt_usage" do
    # Foreign keys
    belongs_to(:prompt, LlmPrompts)
    belongs_to(:conversation, LlmConversations)
    belongs_to(:turn, LlmTurns)
    belongs_to(:agent, LlmAgents)

    # Agent identification
    field(:agent_name, :string)

    # Usage context
    field(:context, :map)
    field(:rendered_prompt, :string)

    # Performance metrics
    field(:tokens_used, :integer)
    field(:response_time_ms, :integer)
    field(:success, :boolean, default: true)
    field(:error_message, :string)

    # Cost tracking
    field(:cost, :decimal)

    # Rating and feedback
    field(:rating, :integer)
    field(:feedback, :string)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for prompt usage tracking.

  Required fields: none (all optional to support various usage scenarios)
  Optional fields: prompt_id, conversation_id, turn_id, agent_id, agent_name,
                   context, rendered_prompt, tokens_used, response_time_ms,
                   success, error_message, cost, rating, feedback
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(usage, attrs) do
    usage
    |> cast(attrs, [
      :prompt_id,
      :conversation_id,
      :turn_id,
      :agent_id,
      :agent_name,
      :context,
      :rendered_prompt,
      :tokens_used,
      :response_time_ms,
      :success,
      :error_message,
      :cost,
      :rating,
      :feedback
    ])
    |> validate_length(:agent_name, max: 255)
    |> validate_length(:rendered_prompt, max: 100_000)
    |> validate_length(:error_message, max: 2000)
    |> validate_length(:feedback, max: 5000)
    |> validate_number(:tokens_used, greater_than_or_equal_to: 0)
    |> validate_number(:response_time_ms, greater_than_or_equal_to: 0)
    |> validate_number(:cost, greater_than_or_equal_to: 0)
    |> validate_number(:rating, greater_than_or_equal_to: 1, less_than_or_equal_to: 5)
    |> validate_context()
    |> validate_error_consistency()
    |> foreign_key_constraint(:prompt_id)
    |> foreign_key_constraint(:conversation_id)
    |> foreign_key_constraint(:turn_id)
    |> foreign_key_constraint(:agent_id)
  end

  # Validate context is a map
  defp validate_context(changeset) do
    validate_change(changeset, :context, fn :context, context ->
      case context do
        nil -> []
        %{} -> []
        _ -> [context: "must be a map"]
      end
    end)
  end

  # Validate that error_message is present when success is false
  defp validate_error_consistency(changeset) do
    success = get_field(changeset, :success)
    error_message = get_field(changeset, :error_message)

    case {success, error_message} do
      {false, nil} ->
        add_error(changeset, :error_message, "must be present when success is false")

      {false, ""} ->
        add_error(changeset, :error_message, "must be present when success is false")

      _ ->
        changeset
    end
  end
end
