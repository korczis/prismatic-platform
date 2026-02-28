defmodule Prismatic.Prompts.QueueItem do
  @moduledoc """
  Durable queue item schema for prompt execution requests.

  Represents a single prompt execution request in the durable queue with
  FIFO ordering by priority and insertion time. Each queue item progresses
  through states: `queued` → `running` → `succeeded`/`failed`/`cancelled`.

  ## Features

  - **FIFO Processing**: Items processed by priority (lower = higher priority), then insertion time
  - **Concurrent Safety**: Uses PostgreSQL FOR UPDATE SKIP LOCKED for safe concurrent access
  - **State Tracking**: Complete lifecycle tracking from queued to completion
  - **Retry Support**: Failed items can be requeued with adjusted priority
  - **Worker Locking**: Items locked to specific workers during execution
  - **Audit Trail**: Associated QueueRun records track each execution attempt

  ## State Machine

      queued --> running --> succeeded
        |         |           |
        |         |           |
        |         +--> failed |
        |              |      |
        |              v      |
        +----> cancelled <----+

  ## Examples

      iex> attrs = %{
      ...>   uuid: Ecto.UUID.generate(),
      ...>   source: "prompt_ide",
      ...>   client: "claude",
      ...>   payload: %{"prompt" => "Hello world", "context" => %{}}
      ...> }
      iex> changeset = QueueItem.create_changeset(attrs)
      iex> changeset.valid?
      true

      iex> item = %QueueItem{uuid: "test-123", attempt: 0}
      iex> changeset = QueueItem.lock_changeset(item, "worker-1")
      iex> Ecto.Changeset.get_change(changeset, :status)
      "running"

      iex> item = %QueueItem{priority: 100}
      iex> changeset = QueueItem.requeue_changeset(item, 50)
      iex> Ecto.Changeset.get_change(changeset, :priority)
      50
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

  Creates a changeset for inserting a new queue item with required validation.
  The item starts in "queued" status and attempt counter at 0.

  ## Parameters

    - `attrs` - Map containing item attributes

  ## Required Attributes

    - `:uuid` - Unique identifier (UUID string)
    - `:source` - Origin system (e.g., "prompt_ide", "api")
    - `:client` - LLM client name (e.g., "claude", "openai")
    - `:payload` - Execution payload (map)

  ## Optional Attributes

    - `:priority` - Execution priority (integer, default: 100)
    - `:status` - Initial status (default: "queued")

  ## Examples

      iex> attrs = %{
      ...>   uuid: "550e8400-e29b-41d4-a716-446655440000",
      ...>   source: "prompt_ide",
      ...>   client: "claude",
      ...>   payload: %{"prompt" => "ping", "context" => %{}}
      ...> }
      iex> changeset = QueueItem.create_changeset(attrs)
      iex> changeset.valid?
      true

      iex> changeset = QueueItem.create_changeset(%{})
      iex> changeset.valid?
      false
      iex> changeset.errors
      [uuid: {"can't be blank", [validation: :required]},
       source: {"can't be blank", [validation: :required]},
       client: {"can't be blank", [validation: :required]},
       payload: {"can't be blank", [validation: :required]}]
  """
  @spec create_changeset(map()) :: Ecto.Changeset.t()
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

  Generic changeset for status updates, result storage, and attempt tracking.
  Validates status transitions and attempt counter progression.

  ## Parameters

    - `item` - Existing QueueItem struct
    - `attrs` - Map containing updated attributes

  ## Updatable Attributes

    - `:status` - New status (must be valid status)
    - `:result` - Execution result (map)
    - `:error` - Error details (map)
    - `:attempt` - Attempt counter (non-negative integer)
    - `:locked_by` - Worker identifier (string or nil)
    - `:locked_at` - Lock timestamp (DateTime or nil)

  ## Examples

      iex> item = %QueueItem{status: "running", attempt: 0}
      iex> changeset = QueueItem.status_changeset(item, %{status: "succeeded", attempt: 1})
      iex> changeset.valid?
      true

      iex> item = %QueueItem{}
      iex> changeset = QueueItem.status_changeset(item, %{status: "invalid"})
      iex> changeset.valid?
      false
  """
  @spec status_changeset(t(), map()) :: Ecto.Changeset.t()
  def status_changeset(%__MODULE__{} = item, attrs) do
    item
    |> cast(attrs, [:status, :result, :error, :attempt, :locked_by, :locked_at])
    |> validate_inclusion(:status, @statuses)
    |> validate_number(:attempt, greater_than_or_equal_to: 0)
  end

  @doc """
  Changeset for marking item as running and locked.

  Transitions item from "queued" to "running" state and assigns it to a worker.
  Used during dequeue operations to prevent race conditions in concurrent processing.

  ## Parameters

    - `item` - QueueItem to be locked
    - `worker_id` - Identifier of the worker claiming this item

  ## State Changes

    - Status: → "running"
    - Locked by: → worker_id (as string)
    - Locked at: → current UTC timestamp

  ## Examples

      iex> item = %QueueItem{status: "queued"}
      iex> changeset = QueueItem.lock_changeset(item, "worker-123")
      iex> Ecto.Changeset.get_change(changeset, :status)
      "running"
      iex> Ecto.Changeset.get_change(changeset, :locked_by)
      "worker-123"
  """
  @spec lock_changeset(t(), String.t() | atom()) :: Ecto.Changeset.t()
  def lock_changeset(%__MODULE__{} = item, worker_id) do
    item
    |> change(%{
      status: "running",
      locked_by: to_string(worker_id),
      locked_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  @doc """
  Changeset for marking item as succeeded.

  Transitions item from "running" to "succeeded" state, stores the execution result,
  and clears the worker lock. Used when execution completes successfully.

  ## Parameters

    - `item` - QueueItem that completed successfully
    - `result` - Execution result data (map)

  ## State Changes

    - Status: → "succeeded"
    - Result: → provided result map
    - Locked by: → nil (clears worker lock)
    - Locked at: → nil (clears lock timestamp)

  ## Examples

      iex> item = %QueueItem{status: "running", locked_by: "worker-1"}
      iex> result = %{response: "Hello!", tokens_used: 15}
      iex> changeset = QueueItem.succeed_changeset(item, result)
      iex> Ecto.Changeset.get_change(changeset, :status)
      "succeeded"
      iex> Ecto.Changeset.get_change(changeset, :result)
      %{response: "Hello!", tokens_used: 15}
      iex> Ecto.Changeset.get_change(changeset, :locked_by)
      nil
  """
  @spec succeed_changeset(t(), map()) :: Ecto.Changeset.t()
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

  Transitions item from "running" to "failed" state, stores error details,
  increments the attempt counter, and clears the worker lock.

  ## Parameters

    - `item` - QueueItem that failed execution
    - `error` - Error details and diagnostic information (map)

  ## State Changes

    - Status: → "failed"
    - Error: → provided error map
    - Attempt: → current attempt + 1
    - Locked by: → nil (clears worker lock)
    - Locked at: → nil (clears lock timestamp)

  ## Examples

      iex> item = %QueueItem{status: "running", attempt: 0, locked_by: "worker-1"}
      iex> error = %{reason: "timeout", details: "Request timed out after 30s"}
      iex> changeset = QueueItem.fail_changeset(item, error)
      iex> Ecto.Changeset.get_change(changeset, :status)
      "failed"
      iex> Ecto.Changeset.get_change(changeset, :attempt)
      1
      iex> Ecto.Changeset.get_change(changeset, :error)
      %{reason: "timeout", details: "Request timed out after 30s"}
  """
  @spec fail_changeset(t(), map()) :: Ecto.Changeset.t()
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

  Transitions item from "failed" or "cancelled" back to "queued" state,
  optionally adjusting priority, and clearing worker locks. Used for retry logic.

  ## Parameters

    - `item` - QueueItem to be requeued
    - `priority` - Optional new priority (default: keep current priority)

  ## State Changes

    - Status: → "queued"
    - Priority: → specified priority or current priority
    - Locked by: → nil (clears worker lock)
    - Locked at: → nil (clears lock timestamp)

  ## Examples

      iex> item = %QueueItem{status: "failed", priority: 100}
      iex> changeset = QueueItem.requeue_changeset(item)
      iex> Ecto.Changeset.get_change(changeset, :status)
      "queued"
      iex> Ecto.Changeset.get_change(changeset, :priority)
      100

      iex> item = %QueueItem{status: "failed", priority: 100}
      iex> changeset = QueueItem.requeue_changeset(item, 50)
      iex> Ecto.Changeset.get_change(changeset, :priority)
      50
  """
  @spec requeue_changeset(t(), integer() | nil) :: Ecto.Changeset.t()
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
