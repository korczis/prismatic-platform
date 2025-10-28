defmodule Prismatic.Prompts.QueueRun do
  @moduledoc """
  Audit schema for individual queue item execution runs.

  Tracks each execution attempt of a queue item with timing,
  metrics, and detailed logs for monitoring and debugging.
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
    field :queue_item_uuid, Ecto.UUID
    field :status, :string
    field :started_at, :utc_datetime_usec
    field :finished_at, :utc_datetime_usec
    field :metrics, :map
    field :log, :map

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for starting a new run.
  """
  def start_changeset(attrs) do
    %__MODULE__{}
    |> cast(attrs, [:queue_item_uuid, :status, :started_at, :metrics, :log])
    |> validate_required([:queue_item_uuid, :status, :started_at])
    |> validate_inclusion(:status, @statuses)
    |> put_change(:status, "running")
  end

  @doc """
  Changeset for finishing a run (success or failure).
  """
  def finish_changeset(%__MODULE__{} = run, attrs) do
    run
    |> cast(attrs, [:status, :finished_at, :metrics, :log])
    |> validate_required([:status, :finished_at])
    |> validate_inclusion(:status, @statuses)
  end

  @doc """
  Calculate duration in milliseconds from start to finish.
  """
  def duration_ms(%__MODULE__{started_at: started_at, finished_at: finished_at})
      when not is_nil(started_at) and not is_nil(finished_at) do
    DateTime.diff(finished_at, started_at, :millisecond)
  end

  def duration_ms(_), do: nil
end
