defmodule Prismatic.Societies.Schema.SocietyRun do
  @moduledoc """
  Schema for society runs - execution instances of tasks.

  A run represents a specific execution attempt of a task by a society,
  tracking all activities, decisions, and outputs.

  ## Run Status

  - `:running` - Currently executing
  - `:completed` - Successfully completed
  - `:failed` - Failed with errors
  - `:cancelled` - Cancelled mid-execution
  """

  use Ecto.Schema
  import Ecto.Changeset

  @derive {Jason.Encoder, except: [:__meta__, :society, :task, :artifacts]}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          society_id: binary(),
          task_id: binary(),
          run_number: integer(),
          status: atom(),
          execution_plan: map(),
          execution_log: [map()],
          decisions_made: [map()],
          agent_contributions: map(),
          result: map() | nil,
          error_details: map() | nil,
          duration_ms: integer() | nil,
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "society_runs" do
    belongs_to :society, Prismatic.Societies.Schema.Society
    belongs_to :task, Prismatic.Societies.Schema.SocietyTask

    field :run_number, :integer

    field :status, Ecto.Enum,
      values: [:running, :completed, :failed, :cancelled],
      default: :running

    field :execution_plan, :map, default: %{}
    field :execution_log, {:array, :map}, default: []
    field :decisions_made, {:array, :map}, default: []
    field :agent_contributions, :map, default: %{}

    field :result, :map
    field :error_details, :map

    field :duration_ms, :integer
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec

    # Associations
    has_many :artifacts, Prismatic.Societies.Schema.SocietyArtifact, foreign_key: :run_id

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating a society run.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(run, attrs) do
    run
    |> cast(attrs, [
      :society_id,
      :task_id,
      :run_number,
      :status,
      :execution_plan,
      :execution_log,
      :decisions_made,
      :agent_contributions,
      :result,
      :error_details,
      :duration_ms,
      :started_at,
      :completed_at
    ])
    |> validate_required([:society_id, :task_id, :run_number])
    |> validate_number(:run_number, greater_than: 0)
    |> foreign_key_constraint(:society_id)
    |> foreign_key_constraint(:task_id)
  end

  @doc """
  Changeset for completing a run.
  """
  @spec complete_changeset(t(), map()) :: Ecto.Changeset.t()
  def complete_changeset(run, result) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    duration = DateTime.diff(now, run.started_at, :millisecond)

    run
    |> change(%{
      status: :completed,
      result: result,
      duration_ms: duration,
      completed_at: now
    })
  end

  @doc """
  Changeset for failing a run.
  """
  @spec fail_changeset(t(), map()) :: Ecto.Changeset.t()
  def fail_changeset(run, error_details) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    duration = DateTime.diff(now, run.started_at, :millisecond)

    run
    |> change(%{
      status: :failed,
      error_details: error_details,
      duration_ms: duration,
      completed_at: now
    })
  end

  @doc """
  Adds a log entry to the run.
  """
  @spec add_log_entry(t(), map()) :: Ecto.Changeset.t()
  def add_log_entry(run, log_entry) do
    entry = Map.put(log_entry, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
    updated_log = run.execution_log ++ [entry]

    run
    |> change(execution_log: updated_log)
  end
end
