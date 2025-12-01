defmodule Prismatic.AgentCoordination.Workflow do
  @moduledoc """
  Workflow definition and state machine for multi-agent task coordination.

  Implements a directed acyclic graph (DAG) execution model with:
  - Task dependency management
  - State transitions (pending → running → completed/failed)
  - Progress tracking and metrics
  - Retry logic and error handling
  - Saga pattern for compensating transactions

  ## Workflow States

  - `:pending` - Workflow submitted but not started
  - `:running` - Active execution
  - `:paused` - Temporarily suspended
  - `:completed` - All tasks completed successfully
  - `:failed` - Workflow failed due to task failures
  - `:cancelled` - Manually cancelled by user
  """

  @enforce_keys [:id, :tasks, :state, :created_at]
  defstruct [
    :id,
    :tasks,
    :state,
    :created_at,
    :started_at,
    :completed_at,
    :config,
    :callbacks,
    :metadata,
    :metrics,
    dependencies: %{},
    completed_tasks: [],
    failed_tasks: [],
    running_tasks: []
  ]

  @type workflow_state :: :pending | :running | :paused | :completed | :failed | :cancelled
  @type task_id :: String.t()

  @type t :: %__MODULE__{
          id: String.t(),
          tasks: [map()],
          state: workflow_state(),
          created_at: DateTime.t(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          config: map(),
          callbacks: map(),
          metadata: map(),
          metrics: map(),
          dependencies: %{task_id() => [task_id()]},
          completed_tasks: [task_id()],
          failed_tasks: [task_id()],
          running_tasks: [task_id()]
        }

  @doc """
  Creates a new workflow from a workflow definition.

  ## Examples

      workflow_def = %{
        tasks: [
          %{id: "task-1", agent: "email-intel", action: :analyze},
          %{id: "task-2", agent: "db-core", action: :store, depends_on: ["task-1"]}
        ]
      }

      workflow = Workflow.new(workflow_def, priority: :high)
  """
  @spec new(map(), keyword()) :: t()
  def new(workflow_def, opts \\ []) do
    workflow_id = generate_workflow_id()

    %__MODULE__{
      id: workflow_id,
      tasks: normalize_tasks(workflow_def.tasks),
      state: :pending,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: build_config(opts),
      callbacks: Map.get(workflow_def, :callbacks, %{}),
      metadata: Keyword.get(opts, :metadata, %{}),
      metrics: initialize_metrics(workflow_def.tasks),
      dependencies: build_dependency_graph(workflow_def.tasks)
    }
  end

  @doc """
  Gets the current status of a workflow.

  Returns comprehensive status information including progress, metrics, and task states.
  """
  @spec get_status(t()) :: map()
  def get_status(workflow) do
    total_tasks = length(workflow.tasks)
    completed = length(workflow.completed_tasks)
    failed = length(workflow.failed_tasks)
    running = length(workflow.running_tasks)
    pending = total_tasks - completed - failed - running

    %{
      id: workflow.id,
      state: workflow.state,
      progress: if(total_tasks > 0, do: completed / total_tasks, else: 0.0),
      total_tasks: total_tasks,
      completed_tasks: completed,
      failed_tasks: failed,
      running_tasks: running,
      pending_tasks: pending,
      created_at: workflow.created_at,
      started_at: workflow.started_at,
      completed_at: workflow.completed_at,
      duration: calculate_duration(workflow),
      metrics: workflow.metrics,
      metadata: workflow.metadata
    }
  end

  @doc """
  Gets the next batch of tasks ready for execution.

  Returns tasks whose dependencies are satisfied and are not yet running or completed.
  """
  @spec get_next_tasks(t()) :: {t(), [map()]}
  def get_next_tasks(workflow) do
    next_tasks =
      workflow.tasks
      |> Enum.filter(fn task ->
        task_ready_for_execution?(task, workflow)
      end)
      |> Enum.take(workflow.config.max_concurrent_tasks)

    updated_workflow =
      if length(next_tasks) > 0 do
        %{
          workflow
          | running_tasks: workflow.running_tasks ++ Enum.map(next_tasks, & &1.id),
            state: if(workflow.state == :pending, do: :running, else: workflow.state),
            started_at: workflow.started_at || DateTime.utc_now() |> DateTime.truncate(:second)
        }
      else
        workflow
      end

    {updated_workflow, next_tasks}
  end

  @doc """
  Marks a task as completed with its result.
  """
  @spec mark_task_completed(t(), task_id(), term()) :: t()
  def mark_task_completed(workflow, task_id, result) do
    task = get_task(workflow, task_id)
    updated_task = Map.put(task, :result, result)

    %{
      workflow
      | tasks: update_task_in_list(workflow.tasks, task_id, updated_task),
        completed_tasks: [task_id | workflow.completed_tasks],
        running_tasks: List.delete(workflow.running_tasks, task_id),
        metrics: update_task_metrics(workflow.metrics, task_id, :completed)
    }
    |> check_workflow_completion()
  end

  @doc """
  Marks a task as failed with error information.
  """
  @spec fail_task(t(), task_id(), term()) :: t()
  def fail_task(workflow, task_id, error) do
    task = get_task(workflow, task_id)
    updated_task = Map.put(task, :error, error)

    %{
      workflow
      | tasks: update_task_in_list(workflow.tasks, task_id, updated_task),
        failed_tasks: [task_id | workflow.failed_tasks],
        running_tasks: List.delete(workflow.running_tasks, task_id),
        metrics: update_task_metrics(workflow.metrics, task_id, :failed)
    }
  end

  @doc """
  Retries a failed task by incrementing its retry count.
  """
  @spec retry_task(t(), task_id()) :: t()
  def retry_task(workflow, task_id) do
    task = get_task(workflow, task_id)
    retry_count = Map.get(task, :retry_count, 0) + 1
    updated_task = Map.put(task, :retry_count, retry_count)

    %{
      workflow
      | tasks: update_task_in_list(workflow.tasks, task_id, updated_task),
        failed_tasks: List.delete(workflow.failed_tasks, task_id),
        metrics: update_task_metrics(workflow.metrics, task_id, :retried)
    }
  end

  @doc """
  Cancels the workflow.
  """
  @spec cancel(t()) :: t()
  def cancel(workflow) do
    %{
      workflow
      | state: :cancelled,
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Pauses the workflow.
  """
  @spec pause(t()) :: t()
  def pause(workflow) do
    %{workflow | state: :paused}
  end

  @doc """
  Resumes a paused workflow.
  """
  @spec resume(t()) :: t()
  def resume(workflow) do
    %{workflow | state: :running}
  end

  @doc """
  Fails the entire workflow due to a critical task failure.
  """
  @spec fail(t(), task_id(), term()) :: t()
  def fail(workflow, task_id, error) do
    workflow
    |> fail_task(task_id, error)
    |> Map.put(:state, :failed)
    |> Map.put(:completed_at, DateTime.utc_now() |> DateTime.truncate(:second))
  end

  @doc """
  Checks if a workflow is currently running.
  """
  @spec running?(t()) :: boolean()
  def running?(workflow), do: workflow.state == :running

  @doc """
  Checks if a workflow has completed successfully.
  """
  @spec completed?(t()) :: boolean()
  def completed?(workflow), do: workflow.state == :completed

  @doc """
  Gets a specific task from the workflow.
  """
  @spec get_task(t(), task_id()) :: map() | nil
  def get_task(workflow, task_id) do
    Enum.find(workflow.tasks, &(&1.id == task_id))
  end

  # Private Functions

  defp normalize_tasks(tasks) do
    Enum.map(tasks, fn task ->
      task
      |> Map.put_new(:id, generate_task_id())
      |> Map.put_new(:timeout, 30_000)
      |> Map.put_new(:retry_count, 0)
      |> Map.put_new(:depends_on, [])
      |> Map.put_new(:status, :pending)
    end)
  end

  defp build_config(opts) do
    %{
      priority: Keyword.get(opts, :priority, :normal),
      timeout: Keyword.get(opts, :timeout, 300_000),
      retry_attempts: Keyword.get(opts, :retry_attempts, 3),
      max_concurrent_tasks: Keyword.get(opts, :max_concurrent_tasks, 10)
    }
  end

  defp initialize_metrics(tasks) do
    %{
      total_tasks: length(tasks),
      started_tasks: 0,
      completed_tasks: 0,
      failed_tasks: 0,
      retried_tasks: 0,
      total_duration: 0,
      task_durations: %{}
    }
  end

  defp build_dependency_graph(tasks) do
    tasks
    |> Enum.map(fn task ->
      {task.id, Map.get(task, :depends_on, [])}
    end)
    |> Enum.into(%{})
  end

  defp task_ready_for_execution?(task, workflow) do
    task_id = task.id

    cond do
      # Already running or completed
      task_id in workflow.running_tasks ->
        false

      task_id in workflow.completed_tasks ->
        false

      task_id in workflow.failed_tasks ->
        false

      # Check dependencies
      true ->
        dependencies = Map.get(workflow.dependencies, task_id, [])
        all_dependencies_completed?(dependencies, workflow.completed_tasks)
    end
  end

  defp all_dependencies_completed?(dependencies, completed_tasks) do
    Enum.all?(dependencies, fn dep_id ->
      dep_id in completed_tasks
    end)
  end

  defp check_workflow_completion(workflow) do
    total_tasks = length(workflow.tasks)
    completed = length(workflow.completed_tasks)
    failed = length(workflow.failed_tasks)

    cond do
      completed == total_tasks ->
        %{
          workflow
          | state: :completed,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      failed > 0 and completed + failed == total_tasks ->
        %{
          workflow
          | state: :failed,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

      true ->
        workflow
    end
  end

  defp calculate_duration(workflow) do
    if workflow.started_at do
      end_time = workflow.completed_at || DateTime.utc_now() |> DateTime.truncate(:second)
      DateTime.diff(end_time, workflow.started_at, :millisecond)
    else
      0
    end
  end

  defp update_task_in_list(tasks, task_id, updated_task) do
    Enum.map(tasks, fn task ->
      if task.id == task_id, do: updated_task, else: task
    end)
  end

  defp update_task_metrics(metrics, _task_id, status) do
    case status do
      :completed ->
        %{metrics | completed_tasks: metrics.completed_tasks + 1}

      :failed ->
        %{metrics | failed_tasks: metrics.failed_tasks + 1}

      :retried ->
        %{metrics | retried_tasks: metrics.retried_tasks + 1}

      _ ->
        metrics
    end
  end

  defp generate_workflow_id do
    "wf_#{:crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)}"
  end

  defp generate_task_id do
    "task_#{:crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)}"
  end
end
