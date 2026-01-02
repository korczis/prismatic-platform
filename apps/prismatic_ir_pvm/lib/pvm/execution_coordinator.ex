defmodule PVM.ExecutionCoordinator do
  @moduledoc """
  Execution Coordinator for PVM system.

  Provides centralized coordination for PVM executions across the platform,
  managing execution lifecycle, resource allocation, scheduling, and monitoring.

  ## Responsibilities

  - **Execution Lifecycle**: Start, monitor, stop, cleanup executions
  - **Resource Management**: Coordinate RuntimeETS instances and shared resources
  - **Scheduling**: Queue and prioritize execution requests
  - **Performance Monitoring**: Track execution metrics and health
  - **Fault Tolerance**: Integration with CircuitBreaker and supervision

  ## Architecture

      ExecutionCoordinator
          ├── Execution Registry (active executions)
          ├── Resource Pool (RuntimeETS instances)
          ├── Scheduler (priority queue)
          ├── Health Monitor (execution status)
          └── Performance Tracker (metrics)

  ## Usage

      # Start coordinator
      {:ok, coordinator} = ExecutionCoordinator.start_link(
        name: :pvm_coordinator,
        max_concurrent_executions: 10,
        resource_pool_size: 20
      )

      # Submit execution request
      {:ok, execution_id} = ExecutionCoordinator.submit_execution(
        coordinator,
        program,
        priority: :high
      )

      # Monitor execution
      status = ExecutionCoordinator.get_execution_status(coordinator, execution_id)

      # Get coordinator statistics
      stats = ExecutionCoordinator.get_stats(coordinator)

  ## Configuration

  - `max_concurrent_executions`: Maximum parallel executions (default: 10)
  - `resource_pool_size`: Pre-allocated RuntimeETS instances (default: 20)
  - `execution_timeout`: Default execution timeout in ms (default: 300_000)
  - `cleanup_interval`: Resource cleanup interval in ms (default: 60_000)
  - `health_check_interval`: Health monitoring interval in ms (default: 30_000)
  """

  use GenServer
  require Logger

  alias PVM.{ParallelExecutor, CircuitBreaker, Program}

  # Default configuration
  @default_max_concurrent 10
  @default_pool_size 20
  @default_execution_timeout 300_000  # 5 minutes
  @default_cleanup_interval 60_000    # 1 minute
  @default_health_check_interval 30_000  # 30 seconds

  # Telemetry events
  @execution_started_event [:pvm, :coordinator, :execution, :started]
  @execution_completed_event [:pvm, :coordinator, :execution, :completed]
  @execution_failed_event [:pvm, :coordinator, :execution, :failed]
  @resource_allocated_event [:pvm, :coordinator, :resource, :allocated]
  @resource_released_event [:pvm, :coordinator, :resource, :released]
  @queue_size_event [:pvm, :coordinator, :queue, :size]
  @health_check_event [:pvm, :coordinator, :health, :check]

  @typedoc "Execution priority level"
  @type priority :: :low | :normal | :high | :critical

  @typedoc "Execution status"
  @type execution_status :: :queued | :running | :completed | :failed | :timeout | :cancelled

  @typedoc "Execution request"
  @type execution_request :: %{
    execution_id: String.t(),
    program: Program.t(),
    priority: priority(),
    submitted_at: DateTime.t(),
    options: keyword()
  }

  @typedoc "Active execution"
  @type active_execution :: %{
    execution_id: String.t(),
    program: Program.t(),
    priority: priority(),
    status: execution_status(),
    started_at: DateTime.t(),
    executor_pid: pid() | nil,
    breaker_pid: pid() | nil,
    result: term() | nil,
    error: term() | nil
  }

  @typedoc "Coordinator statistics"
  @type coordinator_stats :: %{
    total_executions: non_neg_integer(),
    active_executions: non_neg_integer(),
    queued_executions: non_neg_integer(),
    completed_executions: non_neg_integer(),
    failed_executions: non_neg_integer(),
    timeout_executions: non_neg_integer(),
    available_resources: non_neg_integer(),
    allocated_resources: non_neg_integer(),
    average_execution_time: float(),
    success_rate: float()
  }

  @typedoc "Internal coordinator state"
  @type coordinator_state :: %{
    name: atom(),
    config: map(),
    active_executions: %{String.t() => active_execution()},
    execution_queue: :queue.queue(execution_request()),
    resource_pool: %{String.t() => pid()},
    allocated_resources: MapSet.t(String.t()),
    stats: %{
      total: non_neg_integer(),
      completed: non_neg_integer(),
      failed: non_neg_integer(),
      timeout: non_neg_integer(),
      total_execution_time: non_neg_integer()
    },
    cleanup_timer: reference() | nil,
    health_timer: reference() | nil
  }

  # Public API

  @doc """
  Starts the execution coordinator with the given configuration.

  ## Options

  - `:name` - Required. Registered name for the coordinator
  - `:max_concurrent_executions` - Maximum parallel executions (default: 10)
  - `:resource_pool_size` - Pre-allocated RuntimeETS instances (default: 20)
  - `:execution_timeout` - Default execution timeout in ms (default: 300,000)
  - `:cleanup_interval` - Resource cleanup interval in ms (default: 60,000)
  - `:health_check_interval` - Health check interval in ms (default: 30,000)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link given opts.

    iex> PVM.ExecutionCoordinator.start_link([])
    result

    iex> PVM.ExecutionCoordinator.start_link([])
    result

    iex> PVM.ExecutionCoordinator.start_link([])
    result
  """
  def start_link(opts) do
    name = Keyword.fetch!(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Submits a program for execution with optional priority and configuration.

  Returns `{:ok, execution_id}` if the execution is queued or started successfully.
  Returns `{:error, reason}` if the submission fails.

  ## Options

  - `:priority` - Execution priority (:low, :normal, :high, :critical). Default: :normal
  - `:timeout` - Execution timeout in ms. Default: coordinator's default
  - `:parallelism` - Maximum parallelism for execution. Default: auto
  """
  @spec submit_execution(GenServer.server(), Program.t(), keyword()) ::
    {:ok, String.t()} | {:error, term()}
  def submit_execution(coordinator, program, opts \\ []) do
    GenServer.call(coordinator, {:submit_execution, program, opts})
  end

  @doc """
  Gets the current status of an execution.
  """
  @spec get_execution_status(GenServer.server(), String.t()) ::
    {:ok, execution_status()} | {:error, :not_found}
  def get_execution_status(coordinator, execution_id) do
    GenServer.call(coordinator, {:get_execution_status, execution_id})
  end

  @doc """
  Gets detailed information about an execution.
  """
  @spec get_execution_info(GenServer.server(), String.t()) ::
    {:ok, active_execution()} | {:error, :not_found}
  def get_execution_info(coordinator, execution_id) do
    GenServer.call(coordinator, {:get_execution_info, execution_id})
  end

  @doc """
  Cancels a queued or running execution.
  """
  @spec cancel_execution(GenServer.server(), String.t()) :: :ok | {:error, term()}
  @doc """
  Executes cancel execution.

    iex> PVM.ExecutionCoordinator.cancel_execution(arg_1, "id_1")
    result

    iex> PVM.ExecutionCoordinator.cancel_execution(arg_2, "id_2")
    result

    iex> PVM.ExecutionCoordinator.cancel_execution(arg_3, "id_3")
    result
  """
  def cancel_execution(coordinator, execution_id) do
    GenServer.call(coordinator, {:cancel_execution, execution_id})
  end

  @doc """
  Lists all active and queued executions.
  """
  @spec list_executions(GenServer.server()) :: {:ok, [active_execution()]}
  @doc """
  Lists executions given coordinator.

    iex> PVM.ExecutionCoordinator.list_executions(arg_1)
    [...]

    iex> PVM.ExecutionCoordinator.list_executions(arg_2)
    [...]

    iex> PVM.ExecutionCoordinator.list_executions(arg_3)
    [...]
  """
  def list_executions(coordinator) do
    GenServer.call(coordinator, :list_executions)
  end

  @doc """
  Gets comprehensive coordinator statistics.
  """
  @spec get_stats(GenServer.server()) :: coordinator_stats()
  @doc """
  Gets stats given coordinator.

    iex> PVM.ExecutionCoordinator.get_stats(arg_1)
    {:ok, result}

    iex> PVM.ExecutionCoordinator.get_stats(arg_2)
    {:ok, result}

    iex> PVM.ExecutionCoordinator.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(coordinator) do
    GenServer.call(coordinator, :get_stats)
  end

  @doc """
  Forces cleanup of stale resources and completed executions.
  """
  @spec force_cleanup(GenServer.server()) :: :ok
  @doc """
  Executes force cleanup.

    iex> PVM.ExecutionCoordinator.force_cleanup(arg_1)
    result

    iex> PVM.ExecutionCoordinator.force_cleanup(arg_2)
    result

    iex> PVM.ExecutionCoordinator.force_cleanup(arg_3)
    result
  """
  def force_cleanup(coordinator) do
    GenServer.cast(coordinator, :force_cleanup)
  end

  @doc """
  Performs health check on the coordinator and all active executions.
  """
  @spec health_check(GenServer.server()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes health check.

    iex> PVM.ExecutionCoordinator.health_check(arg_1)
    result

    iex> PVM.ExecutionCoordinator.health_check(arg_2)
    result

    iex> PVM.ExecutionCoordinator.health_check(arg_3)
    result
  """
  def health_check(coordinator) do
    GenServer.call(coordinator, :health_check)
  end

  @doc """
  Stops the execution coordinator gracefully.

  Cancels all active and queued executions, releases resources,
  and terminates the coordinator process.

  ## Examples

      :ok = ExecutionCoordinator.stop(coordinator)
  """
  @spec stop(GenServer.server()) :: :ok
  @doc """
  Executes stop.

    iex> PVM.ExecutionCoordinator.stop(arg_1)
    result

    iex> PVM.ExecutionCoordinator.stop(arg_2)
    result

    iex> PVM.ExecutionCoordinator.stop(arg_3)
    result
  """
  def stop(coordinator) do
    GenServer.stop(coordinator, :normal, 5000)
  end

  # GenServer implementation

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PVM.ExecutionCoordinator.init([])
    result

    iex> PVM.ExecutionCoordinator.init([])
    result

    iex> PVM.ExecutionCoordinator.init([])
    result
  """
  def init(opts) do
    name = Keyword.fetch!(opts, :name)

    config = %{
      max_concurrent: Keyword.get(opts, :max_concurrent_executions, @default_max_concurrent),
      pool_size: Keyword.get(opts, :resource_pool_size, @default_pool_size),
      execution_timeout: Keyword.get(opts, :execution_timeout, @default_execution_timeout),
      cleanup_interval: Keyword.get(opts, :cleanup_interval, @default_cleanup_interval),
      health_check_interval: Keyword.get(opts, :health_check_interval, @default_health_check_interval)
    }

    state = %{
      name: name,
      config: config,
      active_executions: %{},
      execution_queue: :queue.new(),
      resource_pool: %{},
      allocated_resources: MapSet.new(),
      stats: %{
        total: 0,
        completed: 0,
        failed: 0,
        timeout: 0,
        total_execution_time: 0
      },
      cleanup_timer: nil,
      health_timer: nil
    }

    # Initialize resource pool
    state = initialize_resource_pool(state)

    # Schedule periodic tasks
    cleanup_timer = schedule_cleanup(config.cleanup_interval)
    health_timer = schedule_health_check(config.health_check_interval)

    state = %{state | cleanup_timer: cleanup_timer, health_timer: health_timer}

    Logger.info("ExecutionCoordinator '#{name}' initialized with #{config.max_concurrent} max concurrent executions")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:submit_execution, program, opts}, _from, state) do
    execution_id = generate_execution_id()
    priority = Keyword.get(opts, :priority, :normal)

    request = %{
      execution_id: execution_id,
      program: program,
      priority: priority,
      submitted_at: DateTime.utc_now() |> DateTime.truncate(:second),
      options: opts
    }

    # Try to start execution immediately or queue it
    case try_start_execution(request, state) do
      {:ok, new_state} ->
        :telemetry.execute(@execution_started_event, %{}, %{
          execution_id: execution_id,
          priority: priority
        })
        {:reply, {:ok, execution_id}, new_state}

      {:queued, new_state} ->
        :telemetry.execute(@queue_size_event, %{size: :queue.len(new_state.execution_queue)}, %{})
        {:reply, {:ok, execution_id}, new_state}
    end
  end

  @impl GenServer
  def handle_call({:get_execution_status, execution_id}, _from, state) do
    case Map.get(state.active_executions, execution_id) do
      nil ->
        # Check if it's in the queue
        in_queue = queue_contains?(state.execution_queue, execution_id)
        if in_queue do
          {:reply, {:ok, :queued}, state}
        else
          {:reply, {:error, :not_found}, state}
        end
      execution ->
        {:reply, {:ok, execution.status}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_execution_info, execution_id}, _from, state) do
    case Map.get(state.active_executions, execution_id) do
      nil -> {:reply, {:error, :not_found}, state}
      execution -> {:reply, {:ok, execution}, state}
    end
  end

  @impl GenServer
  def handle_call({:cancel_execution, execution_id}, _from, state) do
    case Map.get(state.active_executions, execution_id) do
      nil ->
        # Try to remove from queue
        new_queue = queue_remove(state.execution_queue, execution_id)
        new_state = %{state | execution_queue: new_queue}
        {:reply, :ok, new_state}

      execution when execution.status == :running ->
        # Stop running execution
        new_state = stop_execution(execution_id, :cancelled, state)
        {:reply, :ok, new_state}

      _execution ->
        {:reply, {:error, :cannot_cancel}, state}
    end
  end

  @impl GenServer
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> PVM.ExecutionCoordinator.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PVM.ExecutionCoordinator.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PVM.ExecutionCoordinator.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:list_executions, _from, state) do
    active = Map.values(state.active_executions)
    {:reply, {:ok, active}, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = calculate_stats(state)
    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    health_start = System.monotonic_time(:microsecond)

    health_info = %{
      coordinator: :healthy,
      active_executions: map_size(state.active_executions),
      queued_executions: :queue.len(state.execution_queue),
      available_resources: MapSet.size(state.resource_pool |> Map.keys() |> MapSet.new()) - MapSet.size(state.allocated_resources),
      executions_health: check_executions_health(state.active_executions)
    }

    duration = System.monotonic_time(:microsecond) - health_start

    :telemetry.execute(@health_check_event, %{duration_microseconds: duration}, %{
      coordinator: state.name,
      status: :healthy
    })

    {:reply, {:ok, health_info}, state}
  end

  @impl GenServer
  @spec handle_cast(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles cast given state.

    iex> PVM.ExecutionCoordinator.handle_cast(:value, %{})
    result

    iex> PVM.ExecutionCoordinator.handle_cast(:value, %{})
    result

    iex> PVM.ExecutionCoordinator.handle_cast(:value, %{})
    result
  """
  def handle_cast(:force_cleanup, state) do
    new_state = cleanup_resources(state)
    {:noreply, new_state}
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PVM.ExecutionCoordinator.handle_info(:value, %{})
    result

    iex> PVM.ExecutionCoordinator.handle_info(:value, %{})
    result

    iex> PVM.ExecutionCoordinator.handle_info(:value, %{})
    result
  """
  def handle_info(:cleanup_timer, state) do
    new_state = cleanup_resources(state)

    # Reschedule
    cleanup_timer = schedule_cleanup(state.config.cleanup_interval)
    new_state = %{new_state | cleanup_timer: cleanup_timer}

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:health_check_timer, state) do
    # Perform health checks on active executions
    new_state = perform_health_checks(state)

    # Try to start queued executions
    new_state = process_queue(new_state)

    # Reschedule
    health_timer = schedule_health_check(state.config.health_check_interval)
    new_state = %{new_state | health_timer: health_timer}

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info({:execution_completed, execution_id, result}, state) do
    new_state = handle_execution_completion(execution_id, result, state)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info({:execution_failed, execution_id, error}, state) do
    new_state = handle_execution_failure(execution_id, error, state)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info({:DOWN, _ref, :process, pid, reason}, state) do
    # Handle process death
    new_state = handle_process_down(pid, reason, state)
    {:noreply, new_state}
  end

  # Private helper functions

  defp generate_execution_id do
    "exec_#{System.unique_integer([:positive, :monotonic])}"
  end

  defp initialize_resource_pool(state) do
    # Pre-allocate RuntimeETS instances for the pool
    pool = Enum.reduce(1..state.config.pool_size, %{}, fn _i, acc ->
      resource_id = "resource_#{System.unique_integer([:positive])}"
      # Resources will be started on-demand
      Map.put(acc, resource_id, nil)
    end)

    %{state | resource_pool: pool}
  end

  defp try_start_execution(request, state) do
    active_count = map_size(state.active_executions)

    if active_count < state.config.max_concurrent do
      case allocate_resources(request, state) do
        {:ok, resources, new_state} ->
          execution = start_execution_with_resources(request, resources, new_state)
          new_state = %{new_state | active_executions: Map.put(new_state.active_executions, request.execution_id, execution)}

          # Update stats
          new_stats = %{new_state.stats | total: new_state.stats.total + 1}
          new_state = %{new_state | stats: new_stats}

          {:ok, new_state}

        {:error, :no_resources} ->
          # Queue the execution
          new_queue = enqueue_by_priority(state.execution_queue, request)
          new_state = %{state | execution_queue: new_queue}
          {:queued, new_state}
      end
    else
      # Queue the execution
      new_queue = enqueue_by_priority(state.execution_queue, request)
      new_state = %{state | execution_queue: new_queue}
      {:queued, new_state}
    end
  end

  defp allocate_resources(request, state) do
    # Find an available resource
    available = state.resource_pool
    |> Map.keys()
    |> Enum.find(fn resource_id ->
      !MapSet.member?(state.allocated_resources, resource_id)
    end)

    case available do
      nil ->
        {:error, :no_resources}

      resource_id ->
        # Just allocate resource slot - ParallelExecutor will start RuntimeETS
        resources = %{
          resource_id: resource_id
        }

        new_allocated = MapSet.put(state.allocated_resources, resource_id)
        new_state = %{state | allocated_resources: new_allocated}

        :telemetry.execute(@resource_allocated_event, %{}, %{
          execution_id: request.execution_id,
          resource_id: resource_id
        })

        {:ok, resources, new_state}
    end
  end

  defp start_execution_with_resources(request, _resources, _state) do
    # Start ParallelExecutor (it will manage its own RuntimeETS)
    {:ok, executor_pid} = case ParallelExecutor.start_link(request.execution_id) do
      {:ok, pid} -> {:ok, pid}
      {:error, {:already_started, pid}} -> {:ok, pid}
    end

    # Start CircuitBreaker for this execution (use unique name)
    breaker_name = :"breaker_#{request.execution_id}_#{System.unique_integer([:positive])}"
    {:ok, breaker_pid} = case CircuitBreaker.start_link(
      name: breaker_name,
      failure_threshold: 3
    ) do
      {:ok, pid} -> {:ok, pid}
      {:error, {:already_started, pid}} -> {:ok, pid}
    end

    # Monitor processes (ParallelExecutor will manage RuntimeETS)
    Process.monitor(executor_pid)
    Process.monitor(breaker_pid)

    # Start execution asynchronously
    parent = self()
    Task.start(fn ->
      result = CircuitBreaker.call(breaker_pid, fn ->
        ParallelExecutor.execute(executor_pid, request.program)
      end)

      case result do
        {:ok, exec_result} ->
          send(parent, {:execution_completed, request.execution_id, exec_result})
        {:error, error} ->
          send(parent, {:execution_failed, request.execution_id, error})
      end
    end)

    %{
      execution_id: request.execution_id,
      program: request.program,
      priority: request.priority,
      status: :running,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      executor_pid: executor_pid,
      breaker_pid: breaker_pid,
      result: nil,
      error: nil
    }
  end

  defp enqueue_by_priority(queue, request) do
    # Simple FIFO for now, can be enhanced with priority sorting
    :queue.in(request, queue)
  end

  defp queue_contains?(queue, execution_id) do
    :queue.to_list(queue)
    |> Enum.any?(fn req -> req.execution_id == execution_id end)
  end

  defp queue_remove(queue, execution_id) do
    :queue.to_list(queue)
    |> Enum.reject(fn req -> req.execution_id == execution_id end)
    |> :queue.from_list()
  end

  defp handle_execution_completion(execution_id, result, state) do
    case Map.get(state.active_executions, execution_id) do
      nil ->
        state

      execution ->
        duration = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), execution.started_at, :millisecond)

        :telemetry.execute(@execution_completed_event, %{duration_milliseconds: duration}, %{
          execution_id: execution_id,
          priority: execution.priority
        })

        # Update execution
        updated_execution = %{execution |
          status: :completed,
          result: result
        }

        # Update stats
        new_stats = %{state.stats |
          completed: state.stats.completed + 1,
          total_execution_time: state.stats.total_execution_time + duration
        }

        # Release resources
        new_state = release_execution_resources(execution_id, state)
        new_state = %{new_state |
          active_executions: Map.put(new_state.active_executions, execution_id, updated_execution),
          stats: new_stats
        }

        # Try to start queued executions
        process_queue(new_state)
    end
  end

  defp handle_execution_failure(execution_id, error, state) do
    case Map.get(state.active_executions, execution_id) do
      nil ->
        state

      execution ->
        :telemetry.execute(@execution_failed_event, %{}, %{
          execution_id: execution_id,
          priority: execution.priority,
          error: inspect(error)
        })

        # Update execution
        updated_execution = %{execution |
          status: :failed,
          error: error
        }

        # Update stats
        new_stats = %{state.stats | failed: state.stats.failed + 1}

        # Release resources
        new_state = release_execution_resources(execution_id, state)
        new_state = %{new_state |
          active_executions: Map.put(new_state.active_executions, execution_id, updated_execution),
          stats: new_stats
        }

        # Try to start queued executions
        process_queue(new_state)
    end
  end

  defp stop_execution(execution_id, reason, state) do
    case Map.get(state.active_executions, execution_id) do
      nil ->
        state

      execution ->
        # Stop processes
        if execution.executor_pid, do: GenServer.stop(execution.executor_pid, :normal)
        if execution.breaker_pid, do: GenServer.stop(execution.breaker_pid, :normal)

        # Update execution status
        updated_execution = %{execution | status: reason}

        # Release resources
        new_state = release_execution_resources(execution_id, state)
        %{new_state | active_executions: Map.put(new_state.active_executions, execution_id, updated_execution)}
    end
  end

  defp release_execution_resources(execution_id, state) do
    # Find the resource used by this execution
    resource_id = state.allocated_resources
    |> Enum.find(fn rid ->
      case Map.get(state.resource_pool, rid) do
        nil -> false
        _pid -> true
      end
    end)

    if resource_id do
      new_allocated = MapSet.delete(state.allocated_resources, resource_id)

      :telemetry.execute(@resource_released_event, %{}, %{
        execution_id: execution_id,
        resource_id: resource_id
      })

      %{state | allocated_resources: new_allocated}
    else
      state
    end
  end

  defp process_queue(state) do
    active_count = map_size(state.active_executions)

    if active_count < state.config.max_concurrent and not :queue.is_empty(state.execution_queue) do
      case :queue.out(state.execution_queue) do
        {{:value, request}, new_queue} ->
          new_state = %{state | execution_queue: new_queue}

          case try_start_execution(request, new_state) do
            {:ok, final_state} ->
              # Continue processing queue
              process_queue(final_state)

            {:queued, final_state} ->
              # Re-queued, stop processing
              final_state
          end

        {:empty, _queue} ->
          state
      end
    else
      state
    end
  end

  defp cleanup_resources(state) do
    # Remove completed/failed executions older than 1 hour
    cutoff = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -3600, :second)

    new_active = state.active_executions
    |> Enum.filter(fn {_id, execution} ->
      execution.status in [:running, :queued] or
      DateTime.compare(execution.started_at, cutoff) == :gt
    end)
    |> Map.new()

    %{state | active_executions: new_active}
  end

  defp perform_health_checks(state) do
    # Check health of all active executions
    Enum.each(state.active_executions, fn {_id, execution} ->
      if execution.status == :running do
        # Could add timeout checking here
        elapsed = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), execution.started_at, :millisecond)
        if elapsed > state.config.execution_timeout do
          send(self(), {:execution_failed, execution.execution_id, :timeout})
        end
      end
    end)

    state
  end

  defp check_executions_health(active_executions) do
    Enum.map(active_executions, fn {id, execution} ->
      %{
        execution_id: id,
        status: execution.status,
        executor_alive: execution.executor_pid && Process.alive?(execution.executor_pid),
        breaker_alive: execution.breaker_pid && Process.alive?(execution.breaker_pid)
      }
    end)
  end

  defp handle_process_down(pid, reason, state) do
    # Find execution with this pid (ParallelExecutor manages RuntimeETS)
    execution = Enum.find(state.active_executions, fn {_id, exec} ->
      exec.executor_pid == pid or exec.breaker_pid == pid
    end)

    case execution do
      {execution_id, _exec} ->
        Logger.warning("Process #{inspect(pid)} down for execution #{execution_id}: #{inspect(reason)}")
        handle_execution_failure(execution_id, {:process_down, reason}, state)

      nil ->
        state
    end
  end

  defp calculate_stats(state) do
    active = map_size(state.active_executions)
    queued = :queue.len(state.execution_queue)
    available = MapSet.size(Map.keys(state.resource_pool) |> MapSet.new()) - MapSet.size(state.allocated_resources)

    avg_time = if state.stats.completed > 0 do
      state.stats.total_execution_time / state.stats.completed
    else
      0.0
    end

    success_rate = if state.stats.total > 0 do
      state.stats.completed / state.stats.total * 100
    else
      0.0
    end

    %{
      total_executions: state.stats.total,
      active_executions: active,
      queued_executions: queued,
      completed_executions: state.stats.completed,
      failed_executions: state.stats.failed,
      timeout_executions: state.stats.timeout,
      available_resources: available,
      allocated_resources: MapSet.size(state.allocated_resources),
      average_execution_time: avg_time,
      success_rate: success_rate
    }
  end

  defp schedule_cleanup(interval) do
    Process.send_after(self(), :cleanup_timer, interval)
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check_timer, interval)
  end
end
