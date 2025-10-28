defmodule Prismatic.Prompts.QueueItem do
  @moduledoc """
  Durable queue item schema for prompt execution requests.

  Represents a single prompt execution request in the durable queue with
  FIFO ordering by priority and insertion time.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @statuses ~w(queued running succeeded failed cancelled)

  @type t :: %__MODULE__{
          id: String.t(),
          uuid: String.t(),
          source: String.t(),
          client: String.t(),
          priority: integer(),
          status: String.t(),
          payload: map(),
          result: map() | nil,
          error: map() | nil,
          attempt: integer(),
          locked_by: String.t() | nil,
          locked_at: DateTime.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "prompt_queue" do
    field :uuid, Ecto.UUID
    field :source, :string
    field :client, :string
    field :priority, :integer, default: 100
    field :status, :string, default: "queued"
    field :payload, :map
    field :result, :map
    field :error, :map
    field :attempt, :integer, default: 0
    field :locked_by, :string
    field :locked_at, :utc_datetime_usec

    has_many :runs, Prismatic.Prompts.QueueRun, foreign_key: :queue_item_uuid, references: :uuid

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating new queue items.
  """
  def create_changeset(attrs) do
    %__MODULE__{}
    |> cast(attrs, [:uuid, :source, :client, :priority, :status, :payload])
    |> validate_required([:uuid, :source, :client, :payload])
    |> validate_inclusion(:status, @statuses)
    |> validate_number(:priority, greater_than: 0)
    |> unique_constraint(:uuid)
  end

  @doc """
  Changeset for updating queue item status and execution data.
  """
  def status_changeset(%__MODULE__{} = item, attrs) do
    item
    |> cast(attrs, [:status, :result, :error, :attempt, :locked_by, :locked_at])
    |> validate_inclusion(:status, @statuses)
    |> validate_number(:attempt, greater_than_or_equal_to: 0)
  end

  @doc """
  Changeset for marking item as running and locked.
  """
  def lock_changeset(%__MODULE__{} = item, worker_id) do
    item
    |> change(%{
      status: "running",
      locked_by: to_string(worker_id),
      locked_at: DateTime.utc_now()
    })
  end

  @doc """
  Changeset for marking item as succeeded.
  """
  def succeed_changeset(%__MODULE__{} = item, result) do
    item
    |> change(%{
      status: "succeeded",
      result: result,
      locked_by: nil,
      locked_at: nil
    })
  end

  @doc """
  Changeset for marking item as failed and incrementing attempt.
  """
  def fail_changeset(%__MODULE__{} = item, error) do
    item
    |> change(%{
      status: "failed",
      error: error,
      attempt: item.attempt + 1,
      locked_by: nil,
      locked_at: nil
    })
  end

  @doc """
  Changeset for requeuing a failed item.
  """
  def requeue_changeset(%__MODULE__{} = item, priority \\ nil) do
    priority = priority || item.priority

    item
    |> change(%{
      status: "queued",
      priority: priority,
      locked_by: nil,
      locked_at: nil
    })
  end
end
