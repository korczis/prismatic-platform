defmodule PVM.ExecutionSupervisor do
  @moduledoc """
  Supervision tree for PVM execution infrastructure.

  Manages fault-tolerant PVM execution with automatic recovery.
  Supervises critical execution components including runtime registry,
  execution coordinators, and parallel executors.

  ## Features

  - **Automatic Recovery**: Failed processes restart without losing system state
  - **Process Isolation**: Individual execution failures don't crash entire system
  - **Registry Management**: Maintains process registry for execution tracking
  - **Resource Cleanup**: Automatic cleanup of resources on process termination
  - **Performance Monitoring**: Telemetry integration for execution metrics

  ## Supervision Strategy

  Uses `:one_for_one` supervision strategy:
  - If one child crashes, only that child restarts
  - Other processes continue running normally
  - Registry automatically re-registers surviving processes

  ## Example

      # Start the execution supervisor
      {:ok, pid} = PVM.ExecutionSupervisor.start_link([])

      # Supervisor automatically manages all execution infrastructure
      # Applications can immediately start executing PVM programs

  ## Supervised Processes

  1. **PVM.RuntimeRegistry** - Process registry for execution tracking
  2. **PVM.ExecutionCoordinator** - Central execution coordination (future)
  3. **Task.Supervisor** - Parallel execution management (future)
  4. **PVM.CircuitBreaker** - External service protection (future)
  """

  use Supervisor

  require Logger

  @name __MODULE__

  # Telemetry events for monitoring
  @supervisor_start_event [:pvm, :execution_supervisor, :start]
  @supervisor_init_event [:pvm, :execution_supervisor, :init]
  @child_start_event [:pvm, :execution_supervisor, :child_start]
  @child_terminate_event [:pvm, :execution_supervisor, :child_terminate]

  @doc """
  Starts the PVM execution supervisor.

  ## Options

  - `:name` - Name for the supervisor process (default: `#{@name}`)
  - `:max_restarts` - Maximum restarts allowed (default: 3)
  - `:max_seconds` - Maximum seconds for restart window (default: 5)

  ## Examples

      # Default configuration
      {:ok, pid} = PVM.ExecutionSupervisor.start_link([])

      # Custom restart strategy
      {:ok, pid} = PVM.ExecutionSupervisor.start_link([
        max_restarts: 5,
        max_seconds: 10
      ])

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, @name)

    Logger.info("Starting PVM execution supervisor", name: name)

    :telemetry.execute(@supervisor_start_event, %{system_time: System.system_time()}, %{
      name: name,
      opts: opts
    })

    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl Supervisor
  def init(opts) do
    max_restarts = Keyword.get(opts, :max_restarts, 3)
    max_seconds = Keyword.get(opts, :max_seconds, 5)

    Logger.info("Initializing PVM execution supervisor",
      max_restarts: max_restarts,
      max_seconds: max_seconds
    )

    :telemetry.execute(@supervisor_init_event, %{system_time: System.system_time()}, %{
      max_restarts: max_restarts,
      max_seconds: max_seconds
    })

    children = [
      # Critical: Runtime registry for execution tracking
      # Must start first - other components depend on it
      {PVM.RuntimeRegistry, []},

      # Future: Execution coordinator for central coordination
      # {PVM.ExecutionCoordinator, []},

      # Future: Task supervisor for parallel execution
      # {Task.Supervisor, name: PVM.ParallelExecutor.TaskSupervisor},

      # Future: Circuit breaker for external service protection
      # {PVM.CircuitBreaker, []}
    ]

    # Filter out commented future components
    children = Enum.reject(children, fn
      {module, _} -> String.starts_with?(to_string(module), "Elixir.{")
      _ -> false
    end)

    # :one_for_one strategy: Independent process failure isolation
    # If RuntimeRegistry crashes, it restarts without affecting other processes
    opts = [
      strategy: :one_for_one,
      max_restarts: max_restarts,
      max_seconds: max_seconds
    ]

    Logger.info("PVM execution supervisor initialized with #{length(children)} children")

    Supervisor.init(children, opts)
  end

  @doc """
  Gets the PID of a supervised child process.

  ## Parameters

  - `child_id` - The child specification ID (usually the module name)

  ## Examples

      {:ok, registry_pid} = PVM.ExecutionSupervisor.get_child_pid(PVM.RuntimeRegistry)

  """
  @spec get_child_pid(Supervisor.child_id()) :: {:ok, pid()} | {:error, :not_found}
  def get_child_pid(child_id) do
    case Supervisor.which_children(@name) do
      children when is_list(children) ->
        case Enum.find(children, fn {id, _pid, _type, _modules} -> id == child_id end) do
          {^child_id, pid, _type, _modules} when is_pid(pid) -> {:ok, pid}
          {^child_id, :restarting, _type, _modules} -> {:error, :restarting}
          {^child_id, :undefined, _type, _modules} -> {:error, :not_started}
          nil -> {:error, :not_found}
        end

      _ ->
        {:error, :supervisor_not_running}
    end
  end

  @doc """
  Gets the status of all supervised children.

  Returns a list of child specifications with their current status.

  ## Examples

      children = PVM.ExecutionSupervisor.get_children_status()
      # [
      #   %{id: PVM.RuntimeRegistry, pid: #PID<0.123.0>, status: :running},
      #   ...
      # ]

  """
  @spec get_children_status() :: [%{id: term(), pid: pid() | atom(), status: atom()}]
  def get_children_status do
    case Supervisor.which_children(@name) do
      children when is_list(children) ->
        Enum.map(children, fn {id, pid, _type, _modules} ->
          status = case pid do
            pid when is_pid(pid) -> :running
            :restarting -> :restarting
            :undefined -> :not_started
          end

          %{id: id, pid: pid, status: status}
        end)

      _ ->
        []
    end
  end

  @doc """
  Restarts a specific child process.

  ## Parameters

  - `child_id` - The child specification ID to restart

  ## Examples

      :ok = PVM.ExecutionSupervisor.restart_child(PVM.RuntimeRegistry)

  """
  @spec restart_child(Supervisor.child_id()) :: :ok | {:error, term()}
  def restart_child(child_id) do
    Logger.warning("Restarting PVM child process", child_id: child_id)

    :telemetry.execute(@child_terminate_event, %{system_time: System.system_time()}, %{
      child_id: child_id,
      reason: :manual_restart
    })

    case Supervisor.restart_child(@name, child_id) do
      {:ok, _pid} ->
        :telemetry.execute(@child_start_event, %{system_time: System.system_time()}, %{
          child_id: child_id,
          restart_type: :manual
        })

        Logger.info("Successfully restarted PVM child process", child_id: child_id)
        :ok

      {:ok, _pid, _info} ->
        :telemetry.execute(@child_start_event, %{system_time: System.system_time()}, %{
          child_id: child_id,
          restart_type: :manual
        })

        Logger.info("Successfully restarted PVM child process", child_id: child_id)
        :ok

      {:error, reason} = error ->
        Logger.error("Failed to restart PVM child process",
          child_id: child_id,
          reason: reason
        )
        error
    end
  end

  @doc """
  Gets health information for the supervision tree.

  Returns comprehensive health status including:
  - Supervisor status
  - Child process health
  - Restart counts and rates
  - Memory usage

  ## Examples

      health = PVM.ExecutionSupervisor.health_check()
      # %{
      #   status: :healthy,
      #   supervisor_pid: #PID<0.120.0>,
      #   children: 1,
      #   restarts: 0,
      #   memory_usage_kb: 156
      # }

  """
  @spec health_check() :: %{
          status: :healthy | :degraded | :unhealthy,
          supervisor_pid: pid() | nil,
          children: non_neg_integer(),
          running_children: non_neg_integer(),
          restarts: non_neg_integer(),
          memory_usage_kb: non_neg_integer(),
          uptime_seconds: non_neg_integer()
        }
  def health_check do
    supervisor_pid = Process.whereis(@name)

    if supervisor_pid do
      children = get_children_status()
      running_children = Enum.count(children, & &1.status == :running)
      total_children = length(children)

      # Get supervisor memory usage
      memory_info = Process.info(supervisor_pid, :memory)
      memory_usage = case memory_info do
        nil -> 0
        info when is_list(info) -> Keyword.get(info, :memory, 0)
        {:memory, value} -> value
        _ -> 0
      end
      memory_usage_kb = div(memory_usage, 1024)

      # Check restart count (simplified - in production, track this in ETS)
      restart_count = 0  # TODO: Implement actual restart tracking

      # Determine health status
      status = cond do
        running_children == total_children and restart_count < 3 -> :healthy
        running_children > 0 and restart_count < 10 -> :degraded
        true -> :unhealthy
      end

      # Calculate uptime (simplified)
      uptime_seconds = 0  # TODO: Track actual start time

      %{
        status: status,
        supervisor_pid: supervisor_pid,
        children: total_children,
        running_children: running_children,
        restarts: restart_count,
        memory_usage_kb: memory_usage_kb,
        uptime_seconds: uptime_seconds
      }
    else
      %{
        status: :unhealthy,
        supervisor_pid: nil,
        children: 0,
        running_children: 0,
        restarts: 0,
        memory_usage_kb: 0,
        uptime_seconds: 0
      }
    end
  end
end
