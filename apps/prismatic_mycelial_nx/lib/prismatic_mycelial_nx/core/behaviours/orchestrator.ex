defmodule PrismaticMycelialNx.Core.Behaviours.Orchestrator do
  @moduledoc """
  Behaviour for task scheduling and coordination.

  Orchestrators manage the execution of tasks in a dependency graph,
  handling scheduling, execution, and coordination across workers.

  ## Required Callbacks

  - `schedule/2` - Create an execution schedule
  - `execute/1` - Execute a schedule
  - `status/1` - Get schedule status
  - `cancel/1` - Cancel a running schedule

  ## Scheduling Strategies

  1. **Topological** - Execute in dependency order
  2. **Parallel** - Maximum parallelism respecting deps
  3. **Priority** - Priority-weighted scheduling
  4. **Resource-Aware** - Consider resource constraints

  ## Example Implementation

      defmodule MyApp.TaskOrchestrator do
        use PrismaticMycelialNx.Core.Behaviours.Orchestrator

        @impl true
        def schedule(tasks, opts) do
          strategy = Keyword.get(opts, :strategy, :parallel)
          parallelism = Keyword.get(opts, :parallelism, System.schedulers_online())

          schedule = build_schedule(tasks, strategy, parallelism)
          {:ok, schedule}
        end

        @impl true
        def execute(schedule) do
          results = execute_phases(schedule.phases)
          {:ok, results}
        end

        @impl true
        def status(schedule_id) do
          case Registry.lookup(MyRegistry, schedule_id) do
            [{pid, _}] -> GenServer.call(pid, :status, 5_000)
            [] -> {:error, :not_found}
          end
        end

        @impl true
        def cancel(schedule_id) do
          case Registry.lookup(MyRegistry, schedule_id) do
            [{pid, _}] -> GenServer.call(pid, :cancel, 5_000)
            [] -> {:error, :not_found}
          end
        end
      end

  ## Flow Integration

      tasks
      |> Flow.from_enumerable()
      |> Flow.partition(key: &task_partition/1)
      |> Flow.reduce(fn -> [] end, &accumulate_tasks/2)
      |> Flow.emit(:state)
      |> Enum.flat_map(&MyOrchestrator.schedule(&1, strategy: :parallel))
  """

  @type schedule :: term()
  @type schedule_id :: term()
  @type task :: term()
  @type results :: map()
  @type status :: %{
          id: schedule_id(),
          state: :pending | :running | :completed | :failed | :cancelled,
          progress: float(),
          tasks_total: non_neg_integer(),
          tasks_completed: non_neg_integer(),
          tasks_failed: non_neg_integer()
        }

  @doc """
  Creates an execution schedule from tasks.

  ## Parameters

  - `tasks` - List of tasks to schedule
  - `opts` - Scheduling options:
    - `:strategy` - Scheduling strategy (`:topological`, `:parallel`, `:priority`)
    - `:parallelism` - Maximum concurrent tasks
    - `:timeout` - Per-task timeout

  ## Returns

  - `{:ok, schedule}` on success
  - `{:error, reason}` on failure (e.g., cycle detected)
  """
  @callback schedule(tasks :: [task()], opts :: keyword()) ::
              {:ok, schedule()} | {:error, term()}

  @doc """
  Executes a schedule.

  ## Parameters

  - `schedule` - The schedule to execute

  ## Returns

  - `{:ok, results}` - Map of task_id => result
  - `{:error, reason}` - Execution failure
  """
  @callback execute(schedule()) :: {:ok, results()} | {:error, term()}

  @doc """
  Gets the status of a running schedule.

  ## Parameters

  - `schedule_id` - Schedule identifier

  ## Returns

  - `{:ok, status}` - Current status
  - `{:error, :not_found}` - Schedule not found
  """
  @callback status(schedule_id()) :: {:ok, status()} | {:error, :not_found}

  @doc """
  Cancels a running schedule.

  ## Parameters

  - `schedule_id` - Schedule identifier

  ## Returns

  - `:ok` - Successfully cancelled
  - `{:error, reason}` - Cancellation failed
  """
  @callback cancel(schedule_id()) :: :ok | {:error, term()}

  @doc """
  Injects default implementations and helpers when used.
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticMycelialNx.Core.Behaviours.Orchestrator

      @doc """
      Schedules and executes tasks in one operation.

      ## Parameters

      - `tasks` - List of tasks
      - `opts` - Options passed to schedule/2

      ## Returns

      - `{:ok, results}` on success
      - `{:error, reason}` on failure
      """
      @spec run(tasks :: [term()], opts :: keyword()) :: {:ok, map()} | {:error, term()}
      def run(tasks, opts \\ []) do
        with {:ok, schedule} <- schedule(tasks, opts),
             {:ok, results} <- execute(schedule) do
          {:ok, results}
        end
      end

      @doc """
      Schedules tasks and returns a stream of results.

      Useful for processing results as they complete.

      ## Parameters

      - `tasks` - List of tasks
      - `opts` - Options passed to schedule/2

      ## Returns

      Stream of `{task_id, result}` tuples.
      """
      @spec stream(tasks :: [term()], opts :: keyword()) :: Enumerable.t()
      def stream(tasks, opts \\ []) do
        {:ok, schedule} = schedule(tasks, opts)
        stream_results(schedule)
      end

      # Default implementation - override for custom streaming
      defp stream_results(schedule) do
        Stream.resource(
          fn -> schedule end,
          fn schedule ->
            case execute(schedule) do
              {:ok, results} -> {Map.to_list(results), :done}
              {:error, _} -> {:halt, :error}
            end
          end,
          fn _ -> :ok end
        )
      end

      defoverridable stream_results: 1
    end
  end
end
