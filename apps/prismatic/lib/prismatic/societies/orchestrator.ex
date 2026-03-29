defmodule Prismatic.Societies.Orchestrator do
  @moduledoc """
  Orchestrator for multi-agent societies.

  Coordinates task execution across societies, managing:
  - Task queuing and prioritization
  - Society selection and assignment
  - Execution monitoring and tracking
  - Result aggregation and reporting
  - Decision-making policies

  ## Architecture

  - **Task Queue** - Priority queue of pending tasks
  - **Society Registry** - Available societies and their capabilities
  - **Execution Monitor** - Tracks running tasks
  - **Decision Engine** - Policy-based task assignment
  - **Knowledge Integration** - Blackboard pattern for shared state

  ## Usage

      # Start orchestrator
      {:ok, pid} = Orchestrator.start_link([])

      # Submit task to society
      task = %{
        title: "Implement user authentication",
        description: "Add JWT-based auth",
        requirements: %{capabilities: ["backend", "security"]},
        priority: :high
      }

      {:ok, task_id} = Orchestrator.submit_task(:tech_team, task)

      # Monitor task status
      {:ok, status} = Orchestrator.task_status(task_id)

      # Get task results
      {:ok, result} = Orchestrator.task_result(task_id)

  """

  use GenServer

  require Logger

  import Ecto.Query, only: [limit: 2]

  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter
  alias Prismatic.Repo
  alias Prismatic.Societies.Schema.{Society, SocietyTask}
  alias Prismatic.Societies.{TechTeam, BlackboardBridge}

  @type task_id :: binary()
  @type society_type :: atom()

  ## Client API

  @doc """
  Starts the orchestrator GenServer.
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Submits a task to a society.

  ## Arguments

  - `society_type` - Type of society to handle task (:tech_team, etc.)
  - `task_params` - Task parameters including:
    - `:title` (required) - Task title
    - `:description` - Task description
    - `:requirements` - Requirements map
    - `:priority` - Task priority (:critical, :high, :normal, :low)
    - `:dependencies` - List of task IDs that must complete first

  ## Returns

  - `{:ok, task_id}` - Task successfully queued
  - `{:error, reason}` - Failed to submit task

  ## Examples

      {:ok, task_id} = Orchestrator.submit_task(:tech_team, %{
        title: "Fix authentication bug",
        priority: :high,
        requirements: %{capabilities: ["security", "backend"]}
      })

  """
  @spec submit_task(society_type(), map()) :: {:ok, task_id()} | {:error, term()}
  def submit_task(society_type, task_params) do
    GenServer.call(__MODULE__, {:submit_task, society_type, task_params}, 30_000)
  end

  @doc """
  Gets current status of a task.

  ## Returns

  - `{:ok, status}` - Task status map
  - `{:error, :not_found}` - Task not found

  """
  @spec task_status(task_id()) :: {:ok, map()} | {:error, term()}
  def task_status(task_id) do
    GenServer.call(__MODULE__, {:task_status, task_id}, 30_000)
  end

  @doc """
  Gets result of a completed task.

  ## Returns

  - `{:ok, result}` - Task result
  - `{:error, :not_completed}` - Task not yet completed
  - `{:error, :not_found}` - Task not found

  """
  @spec task_result(task_id()) :: {:ok, map()} | {:error, term()}
  def task_result(task_id) do
    GenServer.call(__MODULE__, {:task_result, task_id}, 30_000)
  end

  @doc """
  Executes the next task in the queue.

  Dequeues the highest priority task and executes it using the appropriate society.

  ## Returns

  - `{:ok, result}` - Task executed successfully
  - `{:error, :empty_queue}` - No tasks in queue
  - `{:error, reason}` - Execution failed

  """
  @spec execute_next_task() :: {:ok, map()} | {:error, term()}
  def execute_next_task do
    GenServer.call(__MODULE__, :execute_next_task, :timer.minutes(5))
  end

  @doc """
  Lists all tasks for a society.

  ## Arguments

  - `society_type` - Society type
  - `opts` - Filter options:
    - `:status` - Filter by status
    - `:limit` - Max results (default: 100)

  ## Returns

  List of task maps

  """
  @spec list_tasks(society_type(), keyword()) :: [map()]
  def list_tasks(society_type, opts \\ []) do
    GenServer.call(__MODULE__, {:list_tasks, society_type, opts}, 30_000)
  end

  @doc """
  Cancels a pending or running task.

  ## Returns

  - `:ok` - Task cancelled
  - `{:error, :not_found}` - Task not found
  - `{:error, :already_completed}` - Task already completed

  """
  @spec cancel_task(task_id()) :: :ok | {:error, term()}
  def cancel_task(task_id) do
    GenServer.call(__MODULE__, {:cancel_task, task_id}, 30_000)
  end

  @doc """
  Gets orchestrator statistics.

  ## Returns

  Map with orchestrator metrics:
  - `:total_tasks` - Total tasks submitted
  - `:pending_tasks` - Tasks in queue
  - `:running_tasks` - Tasks currently executing
  - `:completed_tasks` - Successfully completed
  - `:failed_tasks` - Failed tasks
  - `:societies` - Society statistics

  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    state = %{
      task_queue: :queue.new(),
      running_tasks: %{},
      societies: %{},
      stats: %{
        total_tasks: 0,
        pending_tasks: 0,
        running_tasks: 0,
        completed_tasks: 0,
        failed_tasks: 0
      }
    }

    # Load societies from database
    societies = load_societies()

    # Subscribe to agent lifecycle events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "agents:lifecycle")

    # Schedule periodic task processing
    schedule_task_processing()

    Logger.info("Society orchestrator started with #{map_size(societies)} societies")

    {:ok, %{state | societies: societies}}
  end

  @impl GenServer
  def handle_call({:submit_task, society_type, task_params}, _from, state) do
    case find_or_create_society(society_type) do
      {:ok, society} ->
        # Create task in database
        task_attrs =
          Map.merge(task_params, %{
            society_id: society.id,
            status: :pending
          })

        case create_task(task_attrs) do
          {:ok, task} ->
            # Emit mycelial step_enqueued event
            RuntimeAdapter.step_enqueued(
              task.id,
              task.id,
              :societies_orchestrator,
              "society-#{society_type}-#{task.id}",
              %{
                society_type: society_type,
                priority: task.priority,
                title: Map.get(task_params, :title),
                requirements: Map.get(task_params, :requirements, %{})
              }
            )

            # Post task start to Blackboard for agent coordination
            BlackboardBridge.post_task_started(task.id, society_type, task_params)

            # Add to queue
            new_queue = :queue.in({task.id, task.priority}, state.task_queue)

            new_state = %{
              state
              | task_queue: new_queue,
                stats: update_in(state.stats, [:total_tasks], &(&1 + 1))
            }

            # Emit telemetry
            :telemetry.execute(
              [:prismatic, :societies, :task_submitted],
              %{count: 1},
              %{society_type: society_type, priority: task.priority}
            )

            {:reply, {:ok, task.id}, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:task_status, task_id}, _from, state) do
    case Repo.get(SocietyTask, task_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      task ->
        status = %{
          id: task.id,
          title: task.title,
          status: task.status,
          priority: task.priority,
          progress_percentage: task.progress_percentage,
          started_at: task.started_at,
          estimated_duration_ms: task.estimated_duration_ms
        }

        {:reply, {:ok, status}, state}
    end
  end

  @impl GenServer
  def handle_call({:task_result, task_id}, _from, state) do
    case Repo.get(SocietyTask, task_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      task ->
        if task.status == :completed do
          {:reply, {:ok, task.result}, state}
        else
          {:reply, {:error, :not_completed}, state}
        end
    end
  end

  @impl GenServer
  def handle_call({:list_tasks, society_type, opts}, _from, state) do
    tasks = query_tasks(society_type, opts)
    {:reply, tasks, state}
  end

  @impl GenServer
  def handle_call({:cancel_task, task_id}, _from, state) do
    case Repo.get(SocietyTask, task_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      task ->
        if task.status in [:completed, :failed] do
          {:reply, {:error, :already_completed}, state}
        else
          # Update task status
          task
          |> SocietyTask.status_changeset(:cancelled)
          |> Repo.update()

          {:reply, :ok, state}
        end
    end
  end

  @impl GenServer
  def handle_call(:execute_next_task, _from, state) do
    case :queue.out(state.task_queue) do
      {{:value, {task_id, _priority}}, new_queue} ->
        # Get task from database
        case Repo.get(SocietyTask, task_id) do
          nil ->
            # Task not found, skip and try next
            {:reply, {:error, :task_not_found}, %{state | task_queue: new_queue}}

          task ->
            # Get society
            case Repo.get(Society, task.society_id) do
              nil ->
                {:reply, {:error, :society_not_found}, %{state | task_queue: new_queue}}

              society ->
                # Execute task based on society type
                result = execute_society_task(society.type, task)

                # Update task status based on result
                case result do
                  {:ok, _task_result} ->
                    task
                    |> Ecto.Changeset.change(%{
                      status: :completed,
                      completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
                      result: elem(result, 1)
                    })
                    |> Repo.update()

                  {:error, _reason} ->
                    task
                    |> Ecto.Changeset.change(%{
                      status: :failed,
                      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
                    })
                    |> Repo.update()
                end

                new_state = %{state | task_queue: new_queue}

                {:reply, result, new_state}
            end
        end

      {:empty, _queue} ->
        {:reply, {:error, :empty_queue}, state}
    end
  end

  @impl GenServer
  def handle_call(:stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl GenServer
  def handle_info(:process_tasks, state) do
    # Process next task in queue if available
    new_state =
      case :queue.out(state.task_queue) do
        {{:value, {task_id, _priority}}, remaining_queue} ->
          # Start task execution
          start_task_execution(task_id, state)
          %{state | task_queue: remaining_queue}

        {:empty, _} ->
          state
      end

    # Schedule next processing cycle
    schedule_task_processing()

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info({:task_completed, task_id, result}, state) do
    # Update task in database
    case Repo.get(SocietyTask, task_id) do
      nil ->
        {:noreply, state}

      task ->
        # Calculate duration
        duration_ms =
          if task.started_at do
            DateTime.diff(
              DateTime.utc_now() |> DateTime.truncate(:second),
              task.started_at,
              :millisecond
            )
          else
            0
          end

        # Load society for context
        society = Repo.get!(Society, task.society_id)

        # Emit mycelial step_finished event
        RuntimeAdapter.step_finished(
          task_id,
          task_id,
          "ok",
          %{
            society_type: society.type,
            title: task.title,
            result_summary: summarize_result(result)
          },
          duration_ms,
          :societies_orchestrator,
          "society-#{society.type}-#{task_id}"
        )

        # Post task completion to Blackboard for agent learning
        BlackboardBridge.post_task_completion(task_id, society.type, result, duration_ms)

        task
        |> Ecto.Changeset.change(%{
          status: :completed,
          result: result,
          progress_percentage: 100,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })
        |> Repo.update()

        # Remove from running tasks
        new_running = Map.delete(state.running_tasks, task_id)

        new_stats = update_in(state.stats, [:completed_tasks], &(&1 + 1))

        {:noreply, %{state | running_tasks: new_running, stats: new_stats}}
    end
  end

  @impl GenServer
  def handle_info({:task_failed, task_id, error}, state) do
    # Update task in database
    case Repo.get(SocietyTask, task_id) do
      nil ->
        {:noreply, state}

      task ->
        # Load society for context
        society = Repo.get!(Society, task.society_id)

        # Emit mycelial step_failed event
        RuntimeAdapter.step_failed(
          task_id,
          task_id,
          error,
          %{
            society_type: society.type,
            title: task.title
          },
          :societies_orchestrator,
          "society-#{society.type}-#{task_id}"
        )

        task
        |> Ecto.Changeset.change(%{
          status: :failed,
          result: %{error: error},
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })
        |> Repo.update()

        # Remove from running tasks
        new_running = Map.delete(state.running_tasks, task_id)

        new_stats = update_in(state.stats, [:failed_tasks], &(&1 + 1))

        {:noreply, %{state | running_tasks: new_running, stats: new_stats}}
    end
  end

  ## Private Helpers

  defp load_societies do
    Society
    |> limit(1000)
    |> Repo.all()
    |> Enum.map(fn society -> {society.type, society} end)
    |> Map.new()
  end

  defp find_or_create_society(society_type) do
    case Repo.get_by(Society, type: society_type) do
      nil ->
        # Create new society
        %Society{}
        |> Society.changeset(%{
          name: society_type_to_name(society_type),
          type: society_type,
          status: :active
        })
        |> Repo.insert()

      society ->
        {:ok, society}
    end
  end

  defp create_task(attrs) do
    %SocietyTask{}
    |> SocietyTask.changeset(attrs)
    |> Repo.insert()
  end

  defp query_tasks(_society_type, _opts) do
    # Implementation would query database with filters
    # Simplified for now
    []
  end

  defp start_task_execution(task_id, _state) do
    # Spawn async task execution
    parent = self()

    Task.start(fn ->
      # Load task
      task = Repo.get!(SocietyTask, task_id)

      # Load society to get type
      society = Repo.get!(Society, task.society_id)

      # Emit mycelial step_started event
      RuntimeAdapter.step_started(
        task_id,
        task_id,
        :societies_orchestrator,
        "society-#{society.type}-#{task_id}",
        %{
          society_type: society.type,
          title: task.title,
          priority: task.priority
        }
      )

      # Execute task (delegates to appropriate society implementation)
      case execute_task_with_society(task) do
        {:ok, result} ->
          send(parent, {:task_completed, task_id, result})

        {:error, reason} ->
          error_message =
            case reason do
              :society_not_found -> "Society not found for task"
              {:society_not_implemented, type} -> "Society type #{type} not yet implemented"
              {:task_execution_failed, details} -> "Task execution failed: #{inspect(details)}"
              other -> "Unknown error: #{inspect(other)}"
            end

          send(parent, {:task_failed, task_id, error_message})
      end
    end)

    :ok
  end

  defp execute_task_with_society(task) do
    # Load society to determine type
    case Repo.get(Society, task.society_id) do
      nil ->
        Logger.error("Society not found: #{task.society_id}")
        {:error, :society_not_found}

      society ->
        # Delegate to appropriate society implementation
        case society.type do
          :tech_team ->
            case TechTeam.execute_task(task) do
              {:ok, result} ->
                {:ok, result}

              {:error, reason} ->
                Logger.error("Tech team task execution failed: #{inspect(reason)}")
                {:error, {:task_execution_failed, reason}}
            end

          other_type ->
            Logger.warning("Society type #{other_type} not yet implemented")
            {:error, {:society_not_implemented, other_type}}
        end
    end
  end

  defp execute_society_task(:tech_team, task) do
    # Execute task using TechTeam society
    TechTeam.execute_task(task)
  end

  defp execute_society_task(society_type, _task) do
    # Other society types not yet implemented
    Logger.warning("Society type #{society_type} not yet implemented")
    {:error, :society_not_implemented}
  end

  defp schedule_task_processing do
    # Process tasks every 5 seconds
    Process.send_after(self(), :process_tasks, :timer.seconds(5))
  end

  defp society_type_to_name(:tech_team), do: "Technical Team"
  defp society_type_to_name(:research_team), do: "Research Team"
  defp society_type_to_name(:operations_team), do: "Operations Team"
  defp society_type_to_name(:security_team), do: "Security Team"
  defp society_type_to_name(type), do: to_string(type) |> String.capitalize()

  defp summarize_result(result) when is_map(result) do
    # Extract key information for telemetry
    Map.take(result, [:status, :summary, :key_findings, :deliverables])
    |> Enum.into(%{})
  end

  defp summarize_result(_result), do: %{}
end
