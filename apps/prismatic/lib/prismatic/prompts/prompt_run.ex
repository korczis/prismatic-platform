defmodule Prismatic.Prompts.PromptRun do
  @moduledoc """
  Ecto schema for prompt_runs table.

  Represents an execution of a prompt with specific parameters and result.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: String.t(),
          prompt_version_id: String.t() | nil,
          agent_id: String.t() | nil,
          client_id: String.t() | nil,
          params_used: map(),
          started_at: DateTime.t(),
          finished_at: DateTime.t() | nil,
          status: String.t(),
          tokens_in: integer(),
          tokens_out: integer(),
          cost: Decimal.t(),
          latency_ms: integer()
        }

  @statuses ~w(running ok error canceled)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "prompt_runs" do
    field :prompt_version_id, :binary_id
    field :agent_id, :string
    field :client_id, :string
    field :params_used, :map, default: %{}
    field :started_at, :utc_datetime
    field :finished_at, :utc_datetime
    field :status, :string, default: "running"
    field :tokens_in, :integer, default: 0
    field :tokens_out, :integer, default: 0
    field :cost, :decimal, default: Decimal.new(0)
    field :latency_ms, :integer, default: 0

    # Virtual fields for our prompt IDE
    field :prompt_name, :string, virtual: true
    field :template, :string, virtual: true
    field :resolved_prompt, :string, virtual: true
    field :result, :string, virtual: true
    field :error_message, :string, virtual: true
  end

  @doc """
  Changeset for creating prompt runs.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(prompt_run, attrs) do
    prompt_run
    |> cast(attrs, [
      :prompt_version_id,
      :agent_id,
      :client_id,
      :params_used,
      :started_at,
      :finished_at,
      :status,
      :tokens_in,
      :tokens_out,
      :cost,
      :latency_ms,
      :prompt_name,
      :template,
      :resolved_prompt,
      :result,
      :error_message
    ])
    |> validate_required([:status])
    |> validate_inclusion(:status, @statuses)
  end

  @doc """
  Create a new prompt run in queued state.
  """
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    %__MODULE__{}
    |> changeset(attrs)
    |> put_change(:status, "running")
    |> put_change(:started_at, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  @doc """
  Update prompt run to completed state.
  """
  @spec complete_changeset(term(), term()) :: term()
  def complete_changeset(prompt_run, attrs) do
    prompt_run
    |> changeset(attrs)
    |> put_change(:status, "ok")
    |> put_change(:finished_at, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  @doc """
  Update prompt run to error state.
  """
  @spec error_changeset(term(), term()) :: term()
  def error_changeset(prompt_run, attrs) do
    prompt_run
    |> changeset(attrs)
    |> put_change(:status, "error")
    |> put_change(:finished_at, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  @doc """
  Calculate latency from started_at to finished_at.
  """
  @spec calculate_latency(t()) :: integer()
  def calculate_latency(%__MODULE__{started_at: started_at, finished_at: finished_at})
      when not is_nil(started_at) and not is_nil(finished_at) do
    DateTime.diff(finished_at, started_at, :millisecond)
  end

  @spec calculate_latency(term()) :: 0
  def calculate_latency(_), do: 0
end
