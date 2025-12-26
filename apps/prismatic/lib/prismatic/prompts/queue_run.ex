defmodule Prismatic.Prompts.QueueRun do
  @moduledoc """
  Audit schema for individual queue item execution runs.

  Tracks each execution attempt of a queue item with timing,
  metrics, and detailed logs for monitoring and debugging. Each QueueItem
  can have multiple QueueRun records representing retry attempts.

  ## Features

  - **Execution Tracking**: Complete lifecycle from start to finish
  - **Performance Metrics**: Latency, token usage, cost tracking
  - **Quality Scoring**: Success rates and execution quality assessment
  - **Audit Trail**: Detailed logging for debugging and monitoring
  - **Duration Calculation**: Automatic timing analysis
  - **Retry Correlation**: Links runs to their parent queue items

  ## State Machine

      created --> running --> succeeded
                     |           |
                     |           |
                     +--> failed-+

  ## Metrics Schema

  The `metrics` field is a JSON map containing execution details:

      %{
        elapsed_ms: 1250,           # Execution duration
        score: 85.5,                # Quality score (0-100)
        score_breakdown: %{         # Detailed scoring
          latency_score: 90.0,
          efficiency_score: 80.0,
          success_score: 100.0
        },
        tokens_used: 420,           # Actual tokens consumed
        tokens_requested: 500,      # Token limit requested
        cost_cents: 0.12,          # Cost in cents
        provider: "claude",         # LLM provider
        worker_id: "executor-1"     # Worker identifier
      }

  ## Examples

      iex> attrs = %{
      ...>   queue_item_uuid: "550e8400-e29b-41d4-a716-446655440000",
      ...>   status: "running",
      ...>   started_at: DateTime.utc_now() |> DateTime.truncate(:second)
      ...> }
      iex> changeset = QueueRun.start_changeset(attrs)
      iex> changeset.valid?
      true

      iex> run = %QueueRun{
      ...>   started_at: ~U[2024-01-01 10:00:00.000000Z],
      ...>   finished_at: ~U[2024-01-01 10:00:01.250000Z]
      ...> }
      iex> QueueRun.duration_ms(run)
      1250
  """

  use Ecto.Schema
  import Ecto.Changeset

  @statuses ~w(running succeeded failed)

  @type t :: %__MODULE__{
          id: String.t(),
          queue_item_uuid: String.t(),
          status: String.t(),
          started_at: DateTime.t() | nil,
          finished_at: DateTime.t() | nil,
          metrics: map() | nil,
          log: map() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "prompt_queue_runs" do
    field :queue_item_uuid, :binary_id
    field :status, :string
    field :started_at, :utc_datetime_usec
    field :finished_at, :utc_datetime_usec
    field :metrics, :map
    field :log, :map

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for starting a new run.

  Creates a changeset for beginning a new execution run. Automatically
  sets status to "running" and validates required fields.

  ## Parameters

    - `attrs` - Map containing run attributes

  ## Required Attributes

    - `:queue_item_uuid` - UUID of the parent queue item
    - `:status` - Initial status (will be overridden to "running")
    - `:started_at` - Execution start timestamp

  ## Optional Attributes

    - `:metrics` - Initial metrics (map)
    - `:log` - Initial log data (map)

  ## Examples

      iex> attrs = %{
      ...>   queue_item_uuid: "550e8400-e29b-41d4-a716-446655440000",
      ...>   status: "running",
      ...>   started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      ...>   metrics: %{worker_id: "executor-1"}
      ...> }
      iex> changeset = QueueRun.start_changeset(attrs)
      iex> changeset.valid?
      true
      iex> Ecto.Changeset.get_change(changeset, :status)
      "running"

      iex> changeset = QueueRun.start_changeset(%{})
      iex> changeset.valid?
      false
      iex> changeset.errors
      [queue_item_uuid: {"can't be blank", [validation: :required]},
       status: {"can't be blank", [validation: :required]},
       started_at: {"can't be blank", [validation: :required]}]
  """
  @spec start_changeset(map()) :: Ecto.Changeset.t()
  def start_changeset(attrs) do
    %__MODULE__{}
    |> cast(attrs, [:queue_item_uuid, :status, :started_at, :metrics, :log])
    |> validate_required([:queue_item_uuid, :status, :started_at])
    |> validate_inclusion(:status, @statuses)
    |> put_change(:status, "running")
  end

  @doc """
  Changeset for finishing a run (success or failure).

  Updates a running execution with completion status, finish timestamp,
  final metrics, and execution logs. Used for both successful and failed completions.

  ## Parameters

    - `run` - Existing QueueRun struct (should be in "running" status)
    - `attrs` - Map containing completion attributes

  ## Required Attributes

    - `:status` - Final status ("succeeded" or "failed")
    - `:finished_at` - Completion timestamp

  ## Optional Attributes

    - `:metrics` - Final execution metrics (map)
    - `:log` - Execution logs and error details (map)

  ## Examples

      iex> run = %QueueRun{status: "running", started_at: DateTime.utc_now() |> DateTime.truncate(:second)}
      iex> attrs = %{
      ...>   status: "succeeded",
      ...>   finished_at: DateTime.utc_now() |> DateTime.truncate(:second),
      ...>   metrics: %{elapsed_ms: 1250, score: 95.5}
      ...> }
      iex> changeset = QueueRun.finish_changeset(run, attrs)
      iex> changeset.valid?
      true

      iex> run = %QueueRun{}
      iex> changeset = QueueRun.finish_changeset(run, %{status: "invalid"})
      iex> changeset.valid?
      false
  """
  @spec finish_changeset(t(), map()) :: Ecto.Changeset.t()
  def finish_changeset(%__MODULE__{} = run, attrs) do
    run
    |> cast(attrs, [:status, :finished_at, :metrics, :log])
    |> validate_required([:status, :finished_at])
    |> validate_inclusion(:status, @statuses)
  end

  @doc """
  Calculate duration in milliseconds from start to finish.

  Computes the execution duration for completed runs. Returns nil for
  incomplete runs (missing start or finish timestamps).

  ## Parameters

    - `run` - QueueRun struct with timing information

  ## Returns

    - Integer duration in milliseconds for completed runs
    - `nil` for incomplete runs

  ## Examples

      iex> run = %QueueRun{
      ...>   started_at: ~U[2024-01-01 10:00:00.000000Z],
      ...>   finished_at: ~U[2024-01-01 10:00:01.250000Z]
      ...> }
      iex> QueueRun.duration_ms(run)
      1250

      iex> run = %QueueRun{started_at: DateTime.utc_now() |> DateTime.truncate(:second), finished_at: nil}
      iex> QueueRun.duration_ms(run)
      nil

      iex> run = %QueueRun{started_at: nil, finished_at: nil}
      iex> QueueRun.duration_ms(run)
      nil
  """
  @spec duration_ms(t()) :: integer() | nil
  def duration_ms(%__MODULE__{started_at: started_at, finished_at: finished_at})
      when not is_nil(started_at) and not is_nil(finished_at) do
    DateTime.diff(finished_at, started_at, :millisecond)
  end

  def duration_ms(_), do: nil
end
