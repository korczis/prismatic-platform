# TACH:PROPERTY_OK - Ecto schema, not pure/stateless (DB-backed mutations)
defmodule Prismatic.Prompts.PromptRun do
  @moduledoc """
  Ecto schema for prompt_runs table.

  Represents an execution of a prompt with specific parameters and result.
  Maps to the prompt_runs table created by CreatePromptHubSystem migration.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: String.t(),
          prompt_id: String.t() | nil,
          executor_type: String.t(),
          executor_ref: String.t() | nil,
          vars: map(),
          rendered_content: String.t() | nil,
          status: String.t(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          duration_ms: integer() | nil,
          usage: map(),
          output: String.t() | nil,
          error_message: String.t() | nil,
          metadata: map()
        }

  @statuses ~w(pending running ok completed error canceled failed)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime_usec]

  schema "prompt_runs" do
    field :prompt_id, :binary_id
    field :executor_type, :string
    field :executor_ref, :string
    field :vars, :map, default: %{}
    field :rendered_content, :string
    field :status, :string, default: "running"
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :duration_ms, :integer
    field :usage, :map, default: %{}
    field :output, :string
    field :error_message, :string
    field :metadata, :map, default: %{}

    timestamps()
  end

  @doc """
  Changeset for creating and updating prompt runs.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(prompt_run, attrs) do
    prompt_run
    |> cast(attrs, [
      :prompt_id,
      :executor_type,
      :executor_ref,
      :vars,
      :rendered_content,
      :status,
      :started_at,
      :completed_at,
      :duration_ms,
      :usage,
      :output,
      :error_message,
      :metadata
    ])
    |> validate_required([:executor_type, :status])
    |> validate_inclusion(:status, @statuses)
  end

  @doc """
  Create a new prompt run changeset.
  """
  @spec create_changeset(map()) :: Ecto.Changeset.t()
  def create_changeset(attrs) do
    %__MODULE__{}
    |> changeset(attrs)
    |> put_change(:status, "running")
    |> put_change(:started_at, DateTime.utc_now() |> DateTime.truncate(:microsecond))
  end

  @doc """
  Update prompt run to completed state.
  """
  @spec complete_changeset(t(), map()) :: Ecto.Changeset.t()
  def complete_changeset(prompt_run, attrs) do
    prompt_run
    |> changeset(attrs)
    |> put_change(:status, "completed")
    |> put_change(:completed_at, DateTime.utc_now() |> DateTime.truncate(:microsecond))
  end

  @doc """
  Update prompt run to error state.
  """
  @spec error_changeset(t(), map()) :: Ecto.Changeset.t()
  def error_changeset(prompt_run, attrs) do
    prompt_run
    |> changeset(attrs)
    |> put_change(:status, "error")
    |> put_change(:completed_at, DateTime.utc_now() |> DateTime.truncate(:microsecond))
  end

  @doc """
  Calculate latency from started_at to completed_at.
  """
  @spec calculate_latency(t()) :: integer()
  def calculate_latency(%__MODULE__{started_at: started_at, completed_at: completed_at})
      when not is_nil(started_at) and not is_nil(completed_at) do
    DateTime.diff(completed_at, started_at, :millisecond)
  end

  @spec calculate_latency(t()) :: 0
  def calculate_latency(_), do: 0
end
