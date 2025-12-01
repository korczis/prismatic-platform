defmodule Prismatic.Agents.Schema.AgentExecution do
  @moduledoc """
  Schema for agent execution tracking - records every agent task execution.

  Provides complete audit trail of agent activities with performance metrics,
  error tracking, and execution context for analysis and debugging.
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          agent_id: binary(),
          execution_id: binary(),
          task_type: String.t(),
          task_description: String.t() | nil,
          input_params: map(),
          output_result: map() | nil,
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          duration_ms: integer() | nil,
          status: String.t(),
          error_message: String.t() | nil,
          error_stacktrace: String.t() | nil,
          user_id: binary() | nil,
          session_id: binary() | nil,
          context: map(),
          inserted_at: DateTime.t()
        }

  schema "agent_executions" do
    belongs_to :agent, Prismatic.Agents.Schema.AgentRegistry, foreign_key: :agent_id
    field :execution_id, :binary_id

    # Execution details
    field :task_type, :string
    field :task_description, :string
    field :input_params, :map, default: %{}
    field :output_result, :map

    # Performance metrics
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :duration_ms, :integer

    # Status and error handling
    # "running", "completed", "failed", "timeout"
    field :status, :string
    field :error_message, :string
    field :error_stacktrace, :string

    # Context
    field :user_id, :binary_id
    field :session_id, :binary_id
    field :context, :map, default: %{}

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @valid_statuses ~w(running completed failed timeout)

  @doc """
  Changeset for creating a new agent execution record.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(execution, attrs) do
    execution
    |> cast(attrs, [
      :agent_id,
      :execution_id,
      :task_type,
      :task_description,
      :input_params,
      :output_result,
      :started_at,
      :completed_at,
      :duration_ms,
      :status,
      :error_message,
      :error_stacktrace,
      :user_id,
      :session_id,
      :context
    ])
    |> validate_required([:agent_id, :execution_id, :task_type, :started_at, :status])
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_number(:duration_ms, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:agent_id)
    |> calculate_duration()
  end

  @doc """
  Changeset for starting an execution.
  """
  @spec start_changeset(map()) :: Ecto.Changeset.t()
  def start_changeset(attrs) do
    %__MODULE__{}
    |> cast(attrs, [
      :agent_id,
      :execution_id,
      :task_type,
      :task_description,
      :input_params,
      :user_id,
      :session_id,
      :context
    ])
    |> validate_required([:agent_id, :task_type])
    |> put_change(:execution_id, Map.get(attrs, :execution_id) || Ecto.UUID.generate())
    |> put_change(:started_at, DateTime.utc_now() |> DateTime.truncate(:second))
    |> put_change(:status, "running")
  end

  @doc """
  Changeset for completing an execution successfully.
  """
  @spec complete_changeset(t(), map()) :: Ecto.Changeset.t()
  def complete_changeset(execution, attrs) do
    execution
    |> cast(attrs, [:output_result])
    |> put_change(:status, "completed")
    |> put_change(:completed_at, DateTime.utc_now() |> DateTime.truncate(:second))
    |> calculate_duration()
  end

  @doc """
  Changeset for marking an execution as failed.
  """
  @spec fail_changeset(t(), String.t(), String.t() | nil) :: Ecto.Changeset.t()
  def fail_changeset(execution, error_message, stacktrace \\ nil) do
    execution
    |> change(
      status: "failed",
      error_message: error_message,
      error_stacktrace: stacktrace,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    )
    |> calculate_duration()
  end

  @doc """
  Changeset for marking an execution as timed out.
  """
  @spec timeout_changeset(t()) :: Ecto.Changeset.t()
  def timeout_changeset(execution) do
    execution
    |> change(
      status: "timeout",
      error_message: "Execution exceeded timeout limit",
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    )
    |> calculate_duration()
  end

  # Query helpers

  @doc """
  Query executions by agent.
  """
  @spec by_agent(binary()) :: Ecto.Query.t()
  def by_agent(agent_id) do
    from e in __MODULE__,
      where: e.agent_id == ^agent_id,
      order_by: [desc: e.started_at]
  end

  @doc """
  Query executions by execution_id (for coordinated multi-agent executions).
  """
  @spec by_execution_id(binary()) :: Ecto.Query.t()
  def by_execution_id(execution_id) do
    from e in __MODULE__,
      where: e.execution_id == ^execution_id,
      order_by: [asc: e.started_at]
  end

  @doc """
  Query executions by status.
  """
  @spec by_status(String.t()) :: Ecto.Query.t()
  def by_status(status) do
    from e in __MODULE__,
      where: e.status == ^status,
      order_by: [desc: e.started_at]
  end

  @doc """
  Query running executions (for monitoring).
  """
  @spec running_executions :: Ecto.Query.t()
  @spec running_executions() :: term()
  def running_executions do
    from e in __MODULE__,
      where: e.status == "running",
      order_by: [asc: e.started_at]
  end

  @doc """
  Query failed executions in time range.
  """
  @spec failed_in_range(DateTime.t(), DateTime.t()) :: Ecto.Query.t()
  def failed_in_range(start_time, end_time) do
    from e in __MODULE__,
      where: e.status == "failed",
      where: e.started_at >= ^start_time and e.started_at <= ^end_time,
      order_by: [desc: e.started_at]
  end

  @doc """
  Query executions by task type.
  """
  @spec by_task_type(String.t()) :: Ecto.Query.t()
  def by_task_type(task_type) do
    from e in __MODULE__,
      where: e.task_type == ^task_type,
      order_by: [desc: e.started_at]
  end

  @doc """
  Query slow executions (above duration threshold).
  """
  @spec slow_executions(integer()) :: Ecto.Query.t()
  def slow_executions(threshold_ms \\ 5000) do
    from e in __MODULE__,
      where: not is_nil(e.duration_ms),
      where: e.duration_ms > ^threshold_ms,
      order_by: [desc: e.duration_ms]
  end

  @doc """
  Query recent executions with limit.
  """
  @spec recent(integer()) :: Ecto.Query.t()
  def recent(limit \\ 100) do
    from e in __MODULE__,
      order_by: [desc: e.started_at],
      limit: ^limit
  end

  @doc """
  Query to get execution statistics for an agent.
  """
  @spec agent_statistics(binary(), DateTime.t()) :: Ecto.Query.t()
  def agent_statistics(agent_id, since) do
    from e in __MODULE__,
      where: e.agent_id == ^agent_id,
      where: e.started_at >= ^since,
      select: %{
        total: count(e.id),
        completed: filter(count(e.id), e.status == "completed"),
        failed: filter(count(e.id), e.status == "failed"),
        timeout: filter(count(e.id), e.status == "timeout"),
        avg_duration_ms: avg(e.duration_ms),
        p50_duration_ms:
          fragment("PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY ?)", e.duration_ms),
        p95_duration_ms:
          fragment("PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY ?)", e.duration_ms),
        p99_duration_ms:
          fragment("PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY ?)", e.duration_ms)
      }
  end

  # Private functions

  defp calculate_duration(changeset) do
    started_at = get_field(changeset, :started_at)
    completed_at = get_field(changeset, :completed_at)

    case {started_at, completed_at} do
      {%DateTime{} = start, %DateTime{} = complete} ->
        duration_ms = DateTime.diff(complete, start, :millisecond)
        put_change(changeset, :duration_ms, duration_ms)

      _ ->
        changeset
    end
  end
end
