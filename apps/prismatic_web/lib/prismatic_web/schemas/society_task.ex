defmodule PrismaticWeb.Schemas.SocietyTask do
  @moduledoc """
  Schema for Society Tasks - individual task management with assignment and status tracking.

  Represents individual tasks within a society that can be assigned to agents,
  tracked for progress, and managed through their lifecycle.
  """

  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Repo
  alias PrismaticWeb.Schemas.Society
  alias PrismaticWeb.Schemas.SocietyWorkflow

  @type task_status :: :pending | :planning | :in_progress | :review | :completed | :failed | :cancelled | :blocked
  @type task_priority :: :critical | :high | :normal | :low | :deferred

  @type t :: %__MODULE__{
          id: String.t(),
          society_id: String.t(),
          workflow_id: String.t() | nil,
          parent_task_id: String.t() | nil,
          title: String.t(),
          description: String.t() | nil,
          status: String.t(),
          priority: String.t(),
          type: String.t(),
          requirements: map(),
          plan: map() | nil,
          result: map() | nil,
          assigned_agents: [String.t()],
          dependencies: [String.t()],
          configuration: map(),
          metadata: map(),
          progress_percentage: integer(),
          estimated_duration_ms: integer() | nil,
          actual_duration_ms: integer() | nil,
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          deadline_at: DateTime.t() | nil,
          society: Society.t() | nil,
          workflow: SocietyWorkflow.t() | nil,
          parent_task: t() | nil,
          subtasks: [t()],
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :society, :workflow, :parent_task, :subtasks]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "society_tasks" do
    field(:title, :string)
    field(:description, :string)
    field(:status, :string, default: "pending")
    field(:priority, :string, default: "normal")
    field(:type, :string, default: "general")

    # Task definition and requirements
    field(:requirements, :map, default: %{})
    field(:plan, :map)
    field(:result, :map)
    field(:assigned_agents, {:array, :string}, default: [])
    field(:dependencies, {:array, :binary_id}, default: [])
    field(:configuration, :map, default: %{})
    field(:metadata, :map, default: %{})

    # Progress tracking
    field(:progress_percentage, :integer, default: 0)
    field(:estimated_duration_ms, :integer)
    field(:actual_duration_ms, :integer)
    field(:started_at, :utc_datetime_usec)
    field(:completed_at, :utc_datetime_usec)
    field(:deadline_at, :utc_datetime_usec)

    # Relationships
    belongs_to(:society, Society)
    belongs_to(:workflow, SocietyWorkflow)
    belongs_to(:parent_task, __MODULE__)
    has_many(:subtasks, __MODULE__, foreign_key: :parent_task_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a society task.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(society_task, attrs) do
    society_task
    |> cast(attrs, [
      :society_id,
      :workflow_id,
      :parent_task_id,
      :title,
      :description,
      :status,
      :priority,
      :type,
      :requirements,
      :plan,
      :result,
      :assigned_agents,
      :dependencies,
      :configuration,
      :metadata,
      :progress_percentage,
      :estimated_duration_ms,
      :actual_duration_ms,
      :started_at,
      :completed_at,
      :deadline_at
    ])
    |> validate_required([:society_id, :title, :status, :priority, :type])
    |> validate_length(:title, min: 1, max: 255)
    |> validate_length(:description, max: 2000)
    |> validate_length(:type, min: 1, max: 100)
    |> validate_inclusion(:status, [
      "pending",
      "planning",
      "in_progress",
      "review",
      "completed",
      "failed",
      "cancelled",
      "blocked"
    ])
    |> validate_inclusion(:priority, ["critical", "high", "normal", "low", "deferred"])
    |> validate_number(:progress_percentage, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_requirements()
    |> validate_plan()
    |> validate_result()
    |> validate_assigned_agents()
    |> validate_dependencies()
    |> validate_configuration()
    |> validate_metadata()
    |> validate_timing()
    |> foreign_key_constraint(:society_id)
    |> foreign_key_constraint(:workflow_id)
    |> foreign_key_constraint(:parent_task_id)
    |> check_constraint(:progress_percentage, name: :valid_progress)
  end

  defp validate_requirements(changeset) do
    validate_change(changeset, :requirements, fn :requirements, requirements ->
      case requirements do
        %{} = _map -> []
        _ -> [requirements: "must be a map"]
      end
    end)
  end

  defp validate_plan(changeset) do
    validate_change(changeset, :plan, fn :plan, plan ->
      case plan do
        nil -> []
        %{} = _map -> []
        _ -> [plan: "must be a map"]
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

  defp validate_assigned_agents(changeset) do
    validate_change(changeset, :assigned_agents, fn :assigned_agents, agents ->
      case agents do
        agents when is_list(agents) ->
          invalid_agents = Enum.reject(agents, &(is_binary(&1) and &1 != ""))
          if Enum.empty?(invalid_agents), do: [], else: [assigned_agents: "contains invalid agent IDs"]

        _ ->
          [assigned_agents: "must be a list"]
      end
    end)
  end

  defp validate_dependencies(changeset) do
    validate_change(changeset, :dependencies, fn :dependencies, dependencies ->
      case dependencies do
        deps when is_list(deps) ->
          invalid_deps = Enum.reject(deps, &is_binary(&1))
          if Enum.empty?(invalid_deps), do: [], else: [dependencies: "must be a list of strings"]

        _ ->
          [dependencies: "must be a list"]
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

  defp validate_timing(changeset) do
    started_at = get_field(changeset, :started_at)
    completed_at = get_field(changeset, :completed_at)
    deadline_at = get_field(changeset, :deadline_at)

    changeset
    |> validate_start_before_completion(started_at, completed_at)
    |> validate_deadline_consistency(started_at, deadline_at)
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

  defp validate_deadline_consistency(changeset, nil, _), do: changeset
  defp validate_deadline_consistency(changeset, _, nil), do: changeset

  defp validate_deadline_consistency(changeset, started_at, deadline_at) do
    if DateTime.after?(started_at, deadline_at) do
      add_error(changeset, :deadline_at, "must be after started_at")
    else
      changeset
    end
  end

  defp validate_duration_consistency(changeset) do
    _actual_duration = get_field(changeset, :actual_duration_ms)
    _estimated_duration = get_field(changeset, :estimated_duration_ms)

    changeset
    |> validate_number(:estimated_duration_ms, greater_than: 0)
    |> validate_number(:actual_duration_ms, greater_than: 0)
  end

  # Database functions

  @doc """
  Creates a new society task.
  """
  @spec create_society_task(term()) :: {:ok, term()} | {:error, term()}
  def create_society_task(attrs \\ %{}) do
    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an existing society task.
  """
  @spec update_society_task(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_society_task(%__MODULE__{} = society_task, attrs) do
    society_task
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a society task.
  """
  @spec delete_society_task(term()) :: :ok | {:error, term()}
  def delete_society_task(%__MODULE__{} = society_task) do
    Repo.delete(society_task)
  end

  @doc """
  Gets a society task by ID.
  """
  def get_society_task!(id) do
    Repo.get!(__MODULE__, id)
  end

  @doc """
  Gets a society task by ID with preloaded associations.
  """
  def get_society_task_with_associations!(id) do
    __MODULE__
    |> Repo.get!(id)
    |> Repo.preload([:society, :workflow, :parent_task, :subtasks])
  end

  @doc """
  Lists all tasks for a society.
  """
  @spec list_tasks_by_society(term()) :: list()
  def list_tasks_by_society(society_id) do
    Repo.all(from(t in __MODULE__, where: t.society_id == ^society_id, limit: 1_000))
  end

  @doc """
  Lists tasks by status.
  """
  @spec list_tasks_by_status(term(), term()) :: list()
  def list_tasks_by_status(society_id, status) do
    Repo.all(from(t in __MODULE__, where: t.society_id == ^society_id and t.status == ^status, limit: 1_000))
  end

  @doc """
  Lists tasks by priority.
  """
  @spec list_tasks_by_priority(term(), term()) :: list()
  def list_tasks_by_priority(society_id, priority) do
    Repo.all(from(t in __MODULE__, where: t.society_id == ^society_id and t.priority == ^priority, limit: 1000))
  end

  @doc """
  Lists tasks assigned to a specific agent.
  """
  @spec list_tasks_by_agent(term(), term()) :: list()
  def list_tasks_by_agent(society_id, agent_id) do
    Repo.all(from(t in __MODULE__, where: t.society_id == ^society_id and ^agent_id in t.assigned_agents, limit: 1000))
  end

  @doc """
  Lists active tasks (not completed, failed, or cancelled).
  """
  @spec list_active_tasks(term()) :: list()
  def list_active_tasks(society_id) do
    Repo.all(
      from(t in __MODULE__,
        where: t.society_id == ^society_id and t.status in ["pending", "planning", "in_progress", "review", "blocked"],
        limit: 1000
      )
    )
  end

  @doc """
  Lists overdue tasks.
  """
  @spec list_overdue_tasks(term()) :: list()
  def list_overdue_tasks(society_id) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    Repo.all(
      from(t in __MODULE__,
        where:
          t.society_id == ^society_id and not is_nil(t.deadline_at) and t.deadline_at < ^now and
            t.status not in ["completed", "cancelled"],
        limit: 1000
      )
    )
  end

  @doc """
  Lists tasks by workflow.
  """
  @spec list_tasks_by_workflow(term()) :: list()
  def list_tasks_by_workflow(workflow_id) do
    Repo.all(from(t in __MODULE__, where: t.workflow_id == ^workflow_id, limit: 1000))
  end

  @doc """
  Lists subtasks of a parent task.
  """
  @spec list_subtasks(term()) :: list()
  def list_subtasks(parent_task_id) do
    Repo.all(from(t in __MODULE__, where: t.parent_task_id == ^parent_task_id, limit: 1000))
  end

  @doc """
  Updates task progress.
  """
  @spec update_progress(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_progress(%__MODULE__{} = task, progress_percentage) do
    task
    |> changeset(%{progress_percentage: progress_percentage})
    |> Repo.update()
  end

  @doc """
  Starts a task.
  """
  @spec start_task(term()) :: {:ok, pid()} | {:error, term()}
  def start_task(%__MODULE__{} = task) do
    task
    |> changeset(%{
      status: "in_progress",
      started_at: DateTime.truncate(DateTime.utc_now(), :second),
      progress_percentage: max(task.progress_percentage, 1)
    })
    |> Repo.update()
  end

  @doc """
  Completes a task.
  """
  @spec complete_task(term(), term()) :: term()
  def complete_task(%__MODULE__{} = task, result \\ %{}) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    actual_duration =
      if task.started_at do
        DateTime.diff(now, task.started_at, :millisecond)
      end

    task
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
  Fails a task.
  """
  @spec fail_task(term(), term()) :: term()
  def fail_task(%__MODULE__{} = task, error_details \\ %{}) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    actual_duration =
      if task.started_at do
        DateTime.diff(now, task.started_at, :millisecond)
      end

    result =
      Map.merge(task.result || %{}, %{
        "error" => error_details,
        "failed_at" => now
      })

    task
    |> changeset(%{
      status: "failed",
      completed_at: now,
      actual_duration_ms: actual_duration,
      result: result
    })
    |> Repo.update()
  end

  @doc """
  Assigns agents to a task.
  """
  @spec assign_agents(term(), term()) :: term()
  def assign_agents(%__MODULE__{} = task, agent_ids) when is_list(agent_ids) do
    task
    |> changeset(%{assigned_agents: agent_ids})
    |> Repo.update()
  end

  @doc """
  Adds an agent to a task.
  """
  @spec add_agent(term(), term()) :: term()
  def add_agent(%__MODULE__{} = task, agent_id) do
    updated_agents = Enum.uniq([agent_id | task.assigned_agents])

    task
    |> changeset(%{assigned_agents: updated_agents})
    |> Repo.update()
  end

  @doc """
  Removes an agent from a task.
  """
  @spec remove_agent(term(), term()) :: term()
  def remove_agent(%__MODULE__{} = task, agent_id) do
    updated_agents = Enum.reject(task.assigned_agents, &(&1 == agent_id))

    task
    |> changeset(%{assigned_agents: updated_agents})
    |> Repo.update()
  end

  @doc """
  Gets task statistics.
  """
  @spec get_task_stats(term()) :: {:ok, term()} | {:error, term()}
  def get_task_stats(%__MODULE__{} = task) do
    duration =
      if task.started_at and task.completed_at do
        DateTime.diff(task.completed_at, task.started_at, :millisecond)
      else
        task.actual_duration_ms
      end

    is_overdue =
      task.deadline_at && DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.after?(task.deadline_at)

    %{
      status: task.status,
      priority: task.priority,
      progress_percentage: task.progress_percentage,
      assigned_agents_count: length(task.assigned_agents),
      dependencies_count: length(task.dependencies),
      estimated_duration_ms: task.estimated_duration_ms,
      actual_duration_ms: duration,
      is_overdue: is_overdue,
      started_at: task.started_at,
      completed_at: task.completed_at,
      deadline_at: task.deadline_at
    }
  end

  @doc """
  Checks if task is ready to start (all dependencies completed).
  """
  def ready_to_start?(%__MODULE__{} = task) do
    if Enum.empty?(task.dependencies) do
      true
    else
      completed_dependencies =
        Repo.aggregate(from(t in __MODULE__, where: t.id in ^task.dependencies and t.status == "completed"), :count)

      completed_dependencies == length(task.dependencies)
    end
  end

  @doc """
  Checks if task is blocked by dependencies.
  """
  def blocked_by_dependencies?(%__MODULE__{} = task) do
    if Enum.empty?(task.dependencies) do
      false
    else
      failed_dependencies =
        Repo.aggregate(
          from(t in __MODULE__, where: t.id in ^task.dependencies and t.status in ["failed", "cancelled"]),
          :count
        )

      failed_dependencies > 0
    end
  end
end
