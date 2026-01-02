defmodule PrismaticCore.Schema.Agent.Execution do
  @moduledoc """
  Core schema for Agent Execution shared across the Prismatic Platform.

  This schema defines the structure for agent execution records, which track
  task executions, performance metrics, and coordination activities across
  the distributed agent system.

  ## Fields

  - `id` - Unique identifier (UUID)
  - `agent_id` - ID of the executing agent
  - `task_id` - Unique task identifier
  - `task_type` - Type of task being executed
  - `status` - Current execution status
  - `input_data` - Task input data
  - `output_data` - Task output data
  - `error_info` - Error information (if failed)
  - `metrics` - Performance metrics
  - `started_at` - Task start timestamp
  - `completed_at` - Task completion timestamp

  ## Execution Status

  - `:pending` - Task is queued but not started
  - `:running` - Task is currently executing
  - `:completed` - Task completed successfully
  - `:failed` - Task failed with error
  - `:cancelled` - Task was cancelled
  - `:timeout` - Task timed out

  ## Usage

      execution = %PrismaticCore.Schema.Agent.Execution{
        agent_id: agent_id,
        task_id: task_id,
        task_type: "osint_analysis",
        status: :running,
        input_data: %{
          target: "example.com",
          analysis_type: "domain_intel"
        },
        started_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

  """

  use Ecto.Schema
  import Ecto.Changeset

  @type execution_status :: :pending | :running | :completed | :failed | :cancelled | :timeout

  @type t :: %__MODULE__{
          id: String.t(),
          agent_id: String.t(),
          task_id: String.t(),
          task_type: String.t(),
          status: execution_status(),
          input_data: map(),
          output_data: map() | nil,
          error_info: map() | nil,
          metrics: map(),
          started_at: NaiveDateTime.t() | nil,
          completed_at: NaiveDateTime.t() | nil,
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__]}
  @primary_key {:id, :binary_id, autogenerate: true}

  schema "agent_executions" do
    field(:agent_id, :binary_id)
    field(:task_id, :string)
    field(:task_type, :string)
    field(:status, Ecto.Enum,
      values: [:pending, :running, :completed, :failed, :cancelled, :timeout],
      default: :pending
    )
    field(:input_data, :map, default: %{})
    field(:output_data, :map)
    field(:error_info, :map)
    field(:metrics, :map, default: %{})
    field(:started_at, :utc_datetime_usec)
    field(:completed_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for an agent execution.

  ## Parameters

    - `execution` - Execution struct (can be empty for creation)
    - `attrs` - Attributes to change

  ## Returns

    - Ecto changeset

  ## Examples

      changeset = PrismaticCore.Schema.Agent.Execution.changeset(%PrismaticCore.Schema.Agent.Execution{}, %{
        agent_id: agent_id,
        task_id: "task-123",
        task_type: "data_analysis",
        input_data: %{dataset: "users.csv"}
      })

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticCore.Schema.Agent.Execution.changeset(arg_1, %{})
    result

    iex> PrismaticCore.Schema.Agent.Execution.changeset(arg_2, %{})
    result

    iex> PrismaticCore.Schema.Agent.Execution.changeset(arg_3, %{})
    result
  """
  def changeset(execution, attrs) do
    execution
    |> cast(attrs, [
      :agent_id,
      :task_id,
      :task_type,
      :status,
      :input_data,
      :output_data,
      :error_info,
      :metrics,
      :started_at,
      :completed_at
    ])
    |> validate_required([:agent_id, :task_id, :task_type])
    |> validate_length(:task_id, min: 1, max: 255)
    |> validate_length(:task_type, min: 1, max: 100)
    |> validate_json_fields()
    |> validate_status_transitions()
    |> unique_constraint(:task_id)
  end

  @doc """
  Creates a changeset for starting task execution.

  ## Parameters

    - `execution` - Existing execution struct
    - `timestamp` - Start timestamp (defaults to now)

  ## Returns

    - Ecto changeset

  """
  @spec start_changeset(t(), NaiveDateTime.t() | nil) :: Ecto.Changeset.t()
  @doc """
  Starts changeset given execution.

    iex> PrismaticCore.Schema.Agent.Execution.start_changeset(arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.Agent.Execution.start_changeset(arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.Agent.Execution.start_changeset(arg_3, arg_3)
    result
  """
  def start_changeset(execution, timestamp \\ nil) do
    timestamp = timestamp || DateTime.utc_now() |> DateTime.truncate(:second)

    execution
    |> cast(%{status: :running, started_at: timestamp}, [:status, :started_at])
    |> validate_required([:status, :started_at])
    |> validate_can_start()
  end

  @doc """
  Creates a changeset for completing task execution.

  ## Parameters

    - `execution` - Existing execution struct
    - `output_data` - Task output data
    - `metrics` - Performance metrics
    - `timestamp` - Completion timestamp (defaults to now)

  ## Returns

    - Ecto changeset

  """
  @spec complete_changeset(t(), map(), map(), NaiveDateTime.t() | nil) :: Ecto.Changeset.t()
  @doc """
  Executes complete changeset.

    iex> PrismaticCore.Schema.Agent.Execution.complete_changeset(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.Agent.Execution.complete_changeset(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.Agent.Execution.complete_changeset(arg_3, arg_3, arg_3, arg_3)
    result
  """
  def complete_changeset(execution, output_data, metrics \\ %{}, timestamp \\ nil) do
    timestamp = timestamp || DateTime.utc_now() |> DateTime.truncate(:second)
    updated_metrics = calculate_final_metrics(execution, metrics, timestamp)

    execution
    |> cast(%{
      status: :completed,
      output_data: output_data,
      metrics: updated_metrics,
      completed_at: timestamp
    }, [:status, :output_data, :metrics, :completed_at])
    |> validate_required([:status, :output_data, :completed_at])
    |> validate_can_complete()
  end

  @doc """
  Creates a changeset for failing task execution.

  ## Parameters

    - `execution` - Existing execution struct
    - `error_info` - Error information
    - `timestamp` - Failure timestamp (defaults to now)

  ## Returns

    - Ecto changeset

  """
  @spec fail_changeset(t(), map(), NaiveDateTime.t() | nil) :: Ecto.Changeset.t()
  @doc """
  Executes fail changeset.

    iex> PrismaticCore.Schema.Agent.Execution.fail_changeset(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.Agent.Execution.fail_changeset(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.Agent.Execution.fail_changeset(arg_3, arg_3, arg_3)
    result
  """
  def fail_changeset(execution, error_info, timestamp \\ nil) do
    timestamp = timestamp || DateTime.utc_now() |> DateTime.truncate(:second)
    updated_metrics = calculate_final_metrics(execution, %{}, timestamp)

    execution
    |> cast(%{
      status: :failed,
      error_info: error_info,
      metrics: updated_metrics,
      completed_at: timestamp
    }, [:status, :error_info, :metrics, :completed_at])
    |> validate_required([:status, :error_info, :completed_at])
  end

  @doc """
  Creates a changeset for cancelling task execution.

  ## Parameters

    - `execution` - Existing execution struct
    - `timestamp` - Cancellation timestamp (defaults to now)

  ## Returns

    - Ecto changeset

  """
  @spec cancel_changeset(t(), NaiveDateTime.t() | nil) :: Ecto.Changeset.t()
  @doc """
  Executes cancel changeset.

    iex> PrismaticCore.Schema.Agent.Execution.cancel_changeset(arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.Agent.Execution.cancel_changeset(arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.Agent.Execution.cancel_changeset(arg_3, arg_3)
    result
  """
  def cancel_changeset(execution, timestamp \\ nil) do
    timestamp = timestamp || DateTime.utc_now() |> DateTime.truncate(:second)
    updated_metrics = calculate_final_metrics(execution, %{}, timestamp)

    execution
    |> cast(%{
      status: :cancelled,
      metrics: updated_metrics,
      completed_at: timestamp
    }, [:status, :metrics, :completed_at])
    |> validate_required([:status, :completed_at])
  end

  @doc """
  Creates a new execution record.

  ## Parameters

    - `agent_id` - ID of the executing agent
    - `task_id` - Unique task identifier
    - `task_type` - Type of task
    - `input_data` - Task input data
    - `opts` - Optional parameters

  ## Returns

    - Execution changeset

  """
  @spec create(String.t(), String.t(), String.t(), map(), keyword()) :: Ecto.Changeset.t()
  @doc """
  Executes create.

    iex> PrismaticCore.Schema.Agent.Execution.create("id_1", "id_1", arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.Agent.Execution.create("id_2", "id_2", arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.Agent.Execution.create("id_3", "id_3", arg_3, arg_3, arg_3)
    result
  """
  def create(agent_id, task_id, task_type, input_data, opts \\ []) do
    attrs = %{
      agent_id: agent_id,
      task_id: task_id,
      task_type: task_type,
      input_data: input_data,
      status: Keyword.get(opts, :status, :pending),
      metrics: Keyword.get(opts, :metrics, %{})
    }

    changeset(%__MODULE__{}, attrs)
  end

  @doc """
  Calculates the execution duration in milliseconds.

  ## Parameters

    - `execution` - Execution struct

  ## Returns

    - Duration in milliseconds or nil if not completed

  """
  @spec duration_ms(t()) :: integer() | nil
  @doc """
  Executes duration ms.

    iex> PrismaticCore.Schema.Agent.Execution.duration_ms(%nil{})
    result

    iex> PrismaticCore.Schema.Agent.Execution.duration_ms(%nil{})
    result

    iex> PrismaticCore.Schema.Agent.Execution.duration_ms(%nil{})
    result
  """
  def duration_ms(%__MODULE__{started_at: nil}), do: nil
  def duration_ms(%__MODULE__{completed_at: nil}), do: nil

  def duration_ms(%__MODULE__{started_at: started_at, completed_at: completed_at}) do
    DateTime.diff(completed_at, started_at, :millisecond)
  end

  @doc """
  Checks if an execution is in a terminal state.

  ## Parameters

    - `execution` - Execution struct

  ## Returns

    - Boolean indicating if execution is complete

  """
  @spec terminal?(t()) :: boolean()
  def terminal?(%__MODULE__{status: status}) do
    status in [:completed, :failed, :cancelled, :timeout]
  end

  @doc """
  Checks if an execution is currently active.

  ## Parameters

    - `execution` - Execution struct

  ## Returns

    - Boolean indicating if execution is active

  """
  @spec active?(t()) :: boolean()
  def active?(%__MODULE__{status: status}) do
    status in [:pending, :running]
  end

  @doc """
  Gets all available execution statuses.

  ## Returns

    - List of status atoms

  """
  @spec statuses() :: [execution_status()]
  def statuses do
    [:pending, :running, :completed, :failed, :cancelled, :timeout]
  end

  @doc """
  Creates a deterministic UUID for an execution based on task ID.

  ## Parameters

    - `task_id` - Task identifier

  ## Returns

    - UUID string

  """
  @spec deterministic_id(String.t()) :: String.t()
  @doc """
  Executes deterministic id.

    iex> PrismaticCore.Schema.Agent.Execution.deterministic_id("id_1")
    result

    iex> PrismaticCore.Schema.Agent.Execution.deterministic_id("id_2")
    result

    iex> PrismaticCore.Schema.Agent.Execution.deterministic_id("id_3")
    result
  """
  def deterministic_id(task_id) do
    PrismaticCore.Utils.UUID.from_domain("execution", task_id)
  end

  # Private helper functions

  defp validate_json_fields(changeset) do
    changeset
    |> validate_json_field(:input_data)
    |> validate_json_field(:output_data)
    |> validate_json_field(:error_info)
    |> validate_json_field(:metrics)
  end

  defp validate_json_field(changeset, field) do
    validate_change(changeset, field, fn ^field, value ->
      case value do
        nil -> []
        %{} = _map -> []
        _ -> [{field, "must be a map"}]
      end
    end)
  end

  defp validate_status_transitions(changeset) do
    old_status = get_field(changeset, :status)
    new_status = get_change(changeset, :status)

    if new_status && old_status && !valid_transition?(old_status, new_status) do
      add_error(changeset, :status, "invalid status transition from #{old_status} to #{new_status}")
    else
      changeset
    end
  end

  defp validate_can_start(changeset) do
    status = get_field(changeset, :status)

    if status != :pending do
      add_error(changeset, :status, "can only start pending executions")
    else
      changeset
    end
  end

  defp validate_can_complete(changeset) do
    status = get_field(changeset, :status)

    if status != :running do
      add_error(changeset, :status, "can only complete running executions")
    else
      changeset
    end
  end

  defp valid_transition?(from, to) do
    case {from, to} do
      {:pending, :running} -> true
      {:pending, :cancelled} -> true
      {:running, :completed} -> true
      {:running, :failed} -> true
      {:running, :cancelled} -> true
      {:running, :timeout} -> true
      _ -> false
    end
  end

  defp calculate_final_metrics(execution, additional_metrics, timestamp) do
    base_metrics = execution.metrics || %{}

    duration_metrics =
      if execution.started_at do
        %{
          duration_ms: DateTime.diff(timestamp, execution.started_at, :millisecond),
          completed_at: timestamp
        }
      else
        %{}
      end

    base_metrics
    |> Map.merge(additional_metrics)
    |> Map.merge(duration_metrics)
  end
end
