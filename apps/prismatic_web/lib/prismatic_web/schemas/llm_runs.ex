defmodule PrismaticWeb.Schemas.LlmRuns do
  @moduledoc """
  Schema for LLM Runs - execution records for agent operations.

  A run tracks the execution of an agent request, including metadata
  about the provider, model, request/response details, and tracing information.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.LlmAgents
  alias PrismaticWeb.Schemas.LlmPrompts

  @type t :: %__MODULE__{
          id: String.t(),
          agent_id: String.t(),
          prompt_id: String.t() | nil,
          provider: String.t(),
          model: String.t(),
          request_meta: map(),
          response_meta: map(),
          trace_id: String.t() | nil,
          agent: LlmAgents.t(),
          prompt: LlmPrompts.t() | nil,
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :agent, :prompt]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_runs" do
    field(:provider, :string)
    field(:model, :string)
    field(:request_meta, :map, default: %{})
    field(:response_meta, :map, default: %{})
    field(:trace_id, :string)

    belongs_to(:agent, LlmAgents)
    belongs_to(:prompt, LlmPrompts)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a run.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(run, attrs) do
    run
    |> cast(attrs, [
      :agent_id,
      :prompt_id,
      :provider,
      :model,
      :request_meta,
      :response_meta,
      :trace_id
    ])
    |> validate_required([:agent_id, :provider, :model])
    |> validate_length(:provider, min: 1, max: 50)
    |> validate_length(:model, min: 1, max: 100)
    |> validate_length(:trace_id, max: 255)
    |> validate_meta_maps()
    |> foreign_key_constraint(:agent_id)
    |> foreign_key_constraint(:prompt_id)
  end

  defp validate_meta_maps(changeset) do
    changeset
    |> validate_change(:request_meta, &validate_meta_map/2)
    |> validate_change(:response_meta, &validate_meta_map/2)
  end

  defp validate_meta_map(field, value) do
    case value do
      %{} -> []
      _ -> [{field, "must be a map"}]
    end
  end
end
