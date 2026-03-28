defmodule PrismaticWeb.Schemas.SocietyExecution do
  @moduledoc """
  Schema for Society Executions - workflow execution instances with progress and results.

  Represents actual executions of workflows within a society, tracking progress,
  state, and results of multi-agent coordinated activities.
  """

  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Repo
  alias PrismaticWeb.Schemas.Society
  alias PrismaticWeb.Schemas.SocietyCollaboration
  alias PrismaticWeb.Schemas.SocietyWorkflow

  @type execution_status :: :pending | :initializing | :running | :paused | :completed | :failed | :cancelled | :timeout
  @type execution_mode :: :normal | :debug | :simulation | :test | :recovery
  @type trigger_type :: :manual | :scheduled | :event | :api | :webhook | :dependency

  @type t :: %__MODULE__{
          id: String.t(),
          society_id: String.t(),
          workflow_id: String.t(),
          parent_execution_id: String.t() | nil,
          status: String.t(),
          execution_mode: String.t(),
          trigger_type: String.t(),
          trigger_data: map(),
          context: map(),
          state: map(),
          result: map() | nil,
          error_details: map() | nil,
          configuration: map(),
          metadata: map(),
          progress_percentage: integer(),
          steps_total: integer(),
          steps_completed: integer(),
          steps_failed: integer(),
          participating_agents: [String.t()],
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          estimated_duration_ms: integer() | nil,
          actual_duration_ms: integer() | nil,
          society: Society.t() | nil,
          workflow: SocietyWorkflow.t() | nil,
          parent_execution: t() | nil,
          child_executions: [t()],
          collaborations: [SocietyCollaboration.t()],
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @derive {Jason.Encoder,
           except: [
             :__meta__,
             :society,
             :workflow,
             :parent_execution,
             :child_executions,
             :collaborations
           ]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "society_executions" do
    field(:status, :string, default: "pending")
    field(:execution_mode, :string, default: "normal")
    field(:trigger_type, :string, default: "manual")
    field(:trigger_data, :map, default: %{})

    # Execution context and state
    field(:context, :map, default: %{})
    field(:state, :map, default: %{})
    field(:result, :map)
    field(:error_details, :map)
    field(:configuration, :map, default: %{})
    field(:metadata, :map, default: %{})

    # Progress and performance tracking
    field(:progress_percentage, :integer, default: 0)
    field(:steps_total, :integer, default: 0)
    field(:steps_completed, :integer, default: 0)
    field(:steps_failed, :integer, default: 0)
    field(:participating_agents, {:array, :string}, default: [])

    # Timing
    field(:started_at, :utc_datetime_usec)
    field(:completed_at, :utc_datetime_usec)
    field(:estimated_duration_ms, :integer)
    field(:actual_duration_ms, :integer)

    # Relationships
    belongs_to(:society, Society)
    belongs_to(:workflow, SocietyWorkflow)
    belongs_to(:parent_execution, __MODULE__)
    has_many(:child_executions, __MODULE__, foreign_key: :parent_execution_id)
    has_many(:collaborations, SocietyCollaboration, foreign_key: :execution_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a society execution.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(society_execution, attrs) do
    society_execution
    |> cast(attrs, [
      :society_id,
      :workflow_id,
      :parent_execution_id,
      :status,
      :execution_mode,
      :trigger_type,
      :trigger_data,
      :context,
      :state,
      :result,
      :error_details,
      :configuration,
      :metadata,
      :progress_percentage,
      :steps_total,
      :steps_completed,
      :steps_failed,
      :participating_agents,
      :started_at,
      :completed_at,
      :estimated_duration_ms,
      :actual_duration_ms
    ])
    |> validate_required([:society_id, :workflow_id, :status, :execution_mode, :trigger_type])
    |> validate_inclusion(:status, [
      "pending",
      "initializing",
      "running",
      "paused",
      "completed",
      "failed",
      "cancelled",
      "timeout"
    ])
    |> validate_inclusion(:execution_mode, ["normal", "debug", "simulation", "test", "recovery"])
    |> validate_inclusion(:trigger_type, ["manual", "scheduled", "event", "api", "webhook", "dependency"])
    |> validate_number(:progress_percentage, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:steps_total, greater_than_or_equal_to: 0)
    |> validate_number(:steps_completed, greater_than_or_equal_to: 0)
    |> validate_number(:steps_failed, greater_than_or_equal_to: 0)
    |> validate_trigger_data()
    |> validate_context()
    |> validate_state()
    |> validate_result()
    |> validate_error_details()
    |> validate_configuration()
    |> validate_metadata()
    |> validate_participating_agents()
    |> validate_timing()
    |> validate_step_consistency()
    |> foreign_key_constraint(:society_id)
    |> foreign_key_constraint(:workflow_id)
    |> foreign_key_constraint(:parent_execution_id)
    |> check_constraint(:progress_percentage, name: :valid_progress)
  end

  defp validate_trigger_data(changeset) do
    validate_change(changeset, :trigger_data, fn :trigger_data, data ->
      case data do
        %{} = _map -> []
        _ -> [trigger_data: "must be a map"]
      end
    end)
  end

  defp validate_context(changeset) do
    validate_change(changeset, :context, fn :context, context ->
      case context do
        %{} = _map -> []
        _ -> [context: "must be a map"]
      end
    end)
  end

  defp validate_state(changeset) do
    validate_change(changeset, :state, fn :state, state ->
      case state do
        %{} = _map -> []
        _ -> [state: "must be a map"]
      end
    end)
  end

  defp validate_result(changeset) do
    validate_change(changeset, :result, fn :result, result ->
      case result do
        nil -> []
        %{} = _map -> []
        _ -> [result: "must be a map"]
      end
    end)
  end

  defp validate_error_details(changeset) do
    validate_change(changeset, :error_details, fn :error_details, details ->
      case details do
        nil -> []
        %{} = _map -> []
        _ -> [error_details: "must be a map"]
      end
    end)
  end

  defp validate_configuration(changeset) do
    validate_change(changeset, :configuration, fn :configuration, config ->
      case config do
        %{} = _map -> []
        _ -> [configuration: "must be a map"]
      end
    end)
  end

  defp validate_metadata(changeset) do
    validate_change(changeset, :metadata, fn :metadata, metadata ->
      case metadata do
        %{} = _map -> []
        _ -> [metadata: "must be a map"]
      end
    end)
  end

  defp validate_participating_agents(changeset) do
    validate_change(changeset, :participating_agents, fn :participating_agents, agents ->
      case agents do
        agents when is_list(agents) ->
          invalid_agents = Enum.reject(agents, &(is_binary(&1) and &1 != ""))
          if Enum.empty?(invalid_agents), do: [], else: [participating_agents: "contains invalid agent IDs"]

        _ ->
          [participating_agents: "must be a list"]
      end
    end)
  end

  defp validate_timing(changeset) do
    started_at = get_field(changeset, :started_at)
    completed_at = get_field(changeset, :completed_at)

    changeset
    |> validate_start_before_completion(started_at, completed_at)
    |> validate_duration_consistency()
  end

  defp validate_start_before_completion(changeset, nil, _), do: changeset
  defp validate_start_before_completion(changeset, _, nil), do: changeset

  defp validate_start_before_completion(changeset, started_at, completed_at) do
    if DateTime.after?(started_at, completed_at) do
      add_error(changeset, :completed_at, "must be after started_at")
    else
      changeset
    end
  end

  defp validate_duration_consistency(changeset) do
    changeset
    |> validate_number(:estimated_duration_ms, greater_than: 0)
    |> validate_number(:actual_duration_ms, greater_than: 0)
  end

  defp validate_step_consistency(changeset) do
    total = get_field(changeset, :steps_total) || 0
    completed = get_field(changeset, :steps_completed) || 0
    failed = get_field(changeset, :steps_failed) || 0

    if completed + failed > total do
      add_error(changeset, :steps_total, "must be greater than or equal to completed + failed steps")
    else
      changeset
    end
  end

  # Database functions

  @doc """
  Creates a new society execution.
  """
  @spec create_society_execution(term()) :: {:ok, term()} | {:error, term()}
  def create_society_execution(attrs \\ %{}) do
    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an existing society execution.
  """
  @spec update_society_execution(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_society_execution(%__MODULE__{} = society_execution, attrs) do
    society_execution
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a society execution.
  """
  @spec delete_society_execution(term()) :: :ok | {:error, term()}
  def delete_society_execution(%__MODULE__{} = society_execution) do
    Repo.delete(society_execution)
  end

  @doc """
  Gets a society execution by ID.
  """
  def get_society_execution!(id) do
    Repo.get!(__MODULE__, id)
  end

  @doc """
  Gets a society execution by ID with preloaded associations.
  """
  def get_society_execution_with_associations!(id) do
    __MODULE__
    |> Repo.get!(id)
    |> Repo.preload([:society, :workflow, :parent_execution, :child_executions, :collaborations])
  end

  @doc """
  Lists all executions for a society.
  """
  @spec list_executions_by_society(term()) :: list()
  def list_executions_by_society(society_id) do
    from(e in __MODULE__, where: e.society_id == ^society_id)
    |> order_by([e], desc: e.inserted_at)
    |> limit(1_000)
    |> Repo.all()
  end

  @doc """
  Lists executions by status.
  """
  @spec list_executions_by_status(term(), term()) :: list()
  def list_executions_by_status(society_id, status) do
    from(e in __MODULE__, where: e.society_id == ^society_id and e.status == ^status)
    |> order_by([e], desc: e.inserted_at)
    |> limit(1_000)
    |> Repo.all()
  end

  @doc """
  Lists active executions (running, paused, or initializing).
  """
  @spec list_active_executions(term()) :: list()
  def list_active_executions(society_id) do
    from(e in __MODULE__,
      where:
        e.society_id == ^society_id and
          e.status in ["pending", "initializing", "running", "paused"]
    )
    |> order_by([e], desc: e.inserted_at)
    |> limit(1_000)
    |> Repo.all()
  end

  @doc """
  Lists executions by workflow.
  """
  @spec list_executions_by_workflow(term()) :: list()
  def list_executions_by_workflow(workflow_id) do
    from(e in __MODULE__, where: e.workflow_id == ^workflow_id)
    |> order_by([e], desc: e.inserted_at)
    |> limit(1_000)
    |> Repo.all()
  end

  @doc """
  Lists child executions of a parent execution.
  """
  @spec list_child_executions(term()) :: list()
  def list_child_executions(parent_execution_id) do
    from(e in __MODULE__, where: e.parent_execution_id == ^parent_execution_id)
    |> order_by([e], asc: e.inserted_at)
    |> limit(1_000)
    |> Repo.all()
  end

  @doc """
  Starts an execution.
  """
  @spec start_execution(term()) :: {:ok, pid()} | {:error, term()}
  def start_execution(%__MODULE__{} = execution) do
    execution
    |> changeset(%{
      status: "running",
      started_at: DateTime.truncate(DateTime.utc_now(), :second),
      progress_percentage: max(execution.progress_percentage, 1)
    })
    |> Repo.update()
  end

  @doc """
  Pauses an execution.
  """
  @spec pause_execution(term()) :: term()
  def pause_execution(%__MODULE__{} = execution) do
    execution
    |> changeset(%{status: "paused"})
    |> Repo.update()
  end

  @doc """
  Resumes a paused execution.
  """
  @spec resume_execution(term()) :: term()
  def resume_execution(%__MODULE__{} = execution) do
    execution
    |> changeset(%{status: "running"})
    |> Repo.update()
  end

  @doc """
  Completes an execution.
  """
  @spec complete_execution(term(), term()) :: term()
  def complete_execution(%__MODULE__{} = execution, result \\ %{}) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    actual_duration =
      if execution.started_at do
        DateTime.diff(now, execution.started_at, :millisecond)
      end

    execution
    |> changeset(%{
      status: "completed",
      completed_at: now,
      actual_duration_ms: actual_duration,
      progress_percentage: 100,
      result: result
    })
    |> Repo.update()
  end

  @doc """
  Fails an execution.
  """
  @spec fail_execution(term(), term()) :: term()
  def fail_execution(%__MODULE__{} = execution, error_details \\ %{}) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    actual_duration =
      if execution.started_at do
        DateTime.diff(now, execution.started_at, :millisecond)
      end

    execution
    |> changeset(%{
      status: "failed",
      completed_at: now,
      actual_duration_ms: actual_duration,
      error_details: error_details
    })
    |> Repo.update()
  end

  @doc """
  Cancels an execution.
  """
  @spec cancel_execution(term()) :: term()
  def cancel_execution(%__MODULE__{} = execution) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    actual_duration =
      if execution.started_at do
        DateTime.diff(now, execution.started_at, :millisecond)
      end

    execution
    |> changeset(%{
      status: "cancelled",
      completed_at: now,
      actual_duration_ms: actual_duration
    })
    |> Repo.update()
  end

  @doc """
  Updates execution progress.
  """
  @spec update_progress(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_progress(%__MODULE__{} = execution, progress_percentage, steps_completed \\ nil) do
    attrs = %{progress_percentage: progress_percentage}
    attrs = if steps_completed, do: Map.put(attrs, :steps_completed, steps_completed), else: attrs

    execution
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Updates execution state.
  """
  @spec update_state(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_state(%__MODULE__{} = execution, state_updates) do
    updated_state = Map.merge(execution.state, state_updates)

    execution
    |> changeset(%{state: updated_state})
    |> Repo.update()
  end

  @doc """
  Updates execution context.
  """
  @spec update_context(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_context(%__MODULE__{} = execution, context_updates) do
    updated_context = Map.merge(execution.context, context_updates)

    execution
    |> changeset(%{context: updated_context})
    |> Repo.update()
  end

  @doc """
  Adds participating agents to an execution.
  """
  @spec add_participating_agents(term(), term()) :: term()
  def add_participating_agents(%__MODULE__{} = execution, agent_ids) when is_list(agent_ids) do
    updated_agents = Enum.uniq(execution.participating_agents ++ agent_ids)

    execution
    |> changeset(%{participating_agents: updated_agents})
    |> Repo.update()
  end

  @doc """
  Gets execution statistics.
  """
  @spec get_execution_stats(term()) :: {:ok, term()} | {:error, term()}
  def get_execution_stats(%__MODULE__{} = execution) do
    duration =
      if execution.started_at and execution.completed_at do
        DateTime.diff(execution.completed_at, execution.started_at, :millisecond)
      else
        execution.actual_duration_ms
      end

    success_rate =
      if execution.steps_total > 0 do
        execution.steps_completed / execution.steps_total * 100
      else
        0.0
      end

    %{
      status: execution.status,
      execution_mode: execution.execution_mode,
      trigger_type: execution.trigger_type,
      progress_percentage: execution.progress_percentage,
      steps_total: execution.steps_total,
      steps_completed: execution.steps_completed,
      steps_failed: execution.steps_failed,
      success_rate: Float.round(success_rate, 2),
      participating_agents_count: length(execution.participating_agents),
      estimated_duration_ms: execution.estimated_duration_ms,
      actual_duration_ms: duration,
      started_at: execution.started_at,
      completed_at: execution.completed_at
    }
  end

  @doc """
  Checks if execution is active (running or paused).
  """
  def active?(%__MODULE__{} = execution) do
    execution.status in ["pending", "initializing", "running", "paused"]
  end

  @doc """
  Checks if execution is completed (successfully or failed).
  """
  def completed?(%__MODULE__{} = execution) do
    execution.status in ["completed", "failed", "cancelled", "timeout"]
  end

  @doc """
  Gets execution duration in milliseconds.
  """
  @spec get_duration_ms(term()) :: {:ok, term()} | {:error, term()}
  def get_duration_ms(%__MODULE__{} = execution) do
    cond do
      execution.actual_duration_ms ->
        execution.actual_duration_ms

      execution.started_at and execution.completed_at ->
        DateTime.diff(execution.completed_at, execution.started_at, :millisecond)

      execution.started_at ->
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(execution.started_at, :millisecond)

      true ->
        0
    end
  end

  @doc """
  Gets recent executions for a society.
  """
  @spec get_recent_executions(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_recent_executions(society_id, limit \\ 10) do
    Repo.all(from(e in __MODULE__, where: e.society_id == ^society_id, order_by: [desc: e.inserted_at], limit: ^limit))
  end
end
