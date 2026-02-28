defmodule PrismaticWeb.Schemas.LlmTurns do
  @moduledoc """
  Schema for LLM Turns - individual messages in a conversation thread.

  A turn represents a single exchange in a conversation, including
  user messages, assistant responses, system messages, and tool calls.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.LlmCosts
  alias PrismaticWeb.Schemas.LlmTelemetryEvents
  alias PrismaticWeb.Schemas.LlmThreads

  @type role :: :system | :user | :assistant | :tool
  @type t :: %__MODULE__{
          id: String.t(),
          thread_id: String.t(),
          role: role(),
          content: String.t(),
          tool_calls: map() | nil,
          attachments: map() | nil,
          provider: String.t() | nil,
          model: String.t() | nil,
          usage: map() | nil,
          latency_ms: integer() | nil,
          cost: Decimal.t() | nil,
          currency: String.t() | nil,
          error: String.t() | nil,
          started_at: DateTime.t() | nil,
          finished_at: DateTime.t() | nil,
          thread: LlmThreads.t(),
          costs: [LlmCosts.t()],
          telemetry_events: [LlmTelemetryEvents.t()],
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :thread, :costs, :telemetry_events]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_turns" do
    field(:role, Ecto.Enum, values: [:system, :user, :assistant, :tool])
    field(:content, :string)
    field(:tool_calls, :map)
    field(:attachments, :map)
    field(:provider, :string)
    field(:model, :string)
    field(:usage, :map)
    field(:latency_ms, :integer)
    field(:cost, :decimal)
    field(:currency, :string)
    field(:error, :string)
    field(:started_at, :utc_datetime)
    field(:finished_at, :utc_datetime)

    belongs_to(:thread, LlmThreads)
    has_many(:costs, LlmCosts, foreign_key: :turn_id)
    has_many(:telemetry_events, LlmTelemetryEvents, foreign_key: :turn_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a turn.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(turn, attrs) do
    turn
    |> cast(attrs, [
      :thread_id,
      :role,
      :content,
      :tool_calls,
      :attachments,
      :provider,
      :model,
      :usage,
      :latency_ms,
      :cost,
      :currency,
      :error,
      :started_at,
      :finished_at
    ])
    |> validate_required([:thread_id, :role, :content])
    |> validate_length(:content, min: 1, max: 100_000)
    |> validate_length(:provider, max: 50)
    |> validate_length(:model, max: 100)
    |> validate_length(:currency, max: 3)
    |> validate_length(:error, max: 2000)
    |> validate_number(:latency_ms, greater_than_or_equal_to: 0)
    |> validate_number(:cost, greater_than_or_equal_to: 0)
    |> validate_usage()
    |> validate_tool_calls()
    |> validate_attachments()
    |> foreign_key_constraint(:thread_id)
  end

  defp validate_usage(changeset) do
    validate_change(changeset, :usage, fn :usage, usage ->
      case usage do
        nil ->
          []

        %{} = map ->
          errors =
            []
            |> validate_usage_field(map, "input_tokens")
            |> validate_usage_field(map, "output_tokens")

          if Enum.empty?(errors), do: [], else: [usage: "invalid usage data"]

        _ ->
          [usage: "must be a map"]
      end
    end)
  end

  defp validate_usage_field(errors, map, field) do
    case Map.get(map, field) do
      nil -> errors
      value when is_integer(value) and value >= 0 -> errors
      _ -> ["#{field} must be a non-negative integer" | errors]
    end
  end

  defp validate_tool_calls(changeset) do
    validate_change(changeset, :tool_calls, fn :tool_calls, tool_calls ->
      case tool_calls do
        nil -> []
        %{} -> []
        _ -> [tool_calls: "must be a map"]
      end
    end)
  end

  defp validate_attachments(changeset) do
    validate_change(changeset, :attachments, fn :attachments, attachments ->
      case attachments do
        nil -> []
        %{} -> []
        _ -> [attachments: "must be a map"]
      end
    end)
  end
end
