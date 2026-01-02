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
  2. **Dynamic RuntimeETS Supervisor** - ETS runtime processes for ultra-fast execution
  3. **PVM.ExecutionCoordinator** - Central execution coordination (future)
  4. **Task.Supervisor** - Parallel execution management (future)
  5. **PVM.CircuitBreaker** - External service protection (future)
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
  @doc """
  Starts link.

    iex> PVM.ExecutionSupervisor.start_link(arg_1)
    result

    iex> PVM.ExecutionSupervisor.start_link(arg_2)
    result

    iex> PVM.ExecutionSupervisor.start_link(arg_3)
    result
  """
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
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PVM.ExecutionSupervisor.init([])
    result

    iex> PVM.ExecutionSupervisor.init([])
    result

    iex> PVM.ExecutionSupervisor.init([])
    result
  """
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

      # Dynamic supervisor for RuntimeETS processes (ultra-fast execution)
      # Manages individual ETS runtime instances per execution
      {DynamicSupervisor, name: PVM.RuntimeETSSupervisor, strategy: :one_for_one},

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
  @doc """
  Gets child pid given child id.

    iex> PVM.ExecutionSupervisor.get_child_pid("id_1")
    {:ok, result}

    iex> PVM.ExecutionSupervisor.get_child_pid("id_2")
    {:ok, result}

    iex> PVM.ExecutionSupervisor.get_child_pid("id_3")
    {:ok, result}
  """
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
  @doc """
  Executes restart child.

    iex> PVM.ExecutionSupervisor.restart_child("id_1")
    result

    iex> PVM.ExecutionSupervisor.restart_child("id_2")
    result

    iex> PVM.ExecutionSupervisor.restart_child("id_3")
    result
  """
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

      # Get restart count from ETS tracking table
      restart_count = get_restart_count_from_ets()

      # Calculate uptime from supervisor start time stored in ETS
      uptime_seconds = get_uptime_seconds()

      # Determine health status
      status = cond do
        running_children == total_children and restart_count < 3 -> :healthy
        running_children > 0 and restart_count < 10 -> :degraded
        true -> :unhealthy
      end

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

  @doc """
  Starts a new RuntimeETS process under the dynamic supervisor.

  ## Parameters

  - `execution_id` - Unique identifier for the execution
  - `opts` - Options passed to RuntimeETS.start_link/2

  ## Examples

      {:ok, pid} = PVM.ExecutionSupervisor.start_runtime_ets("exec-123")

      {:ok, pid} = PVM.ExecutionSupervisor.start_runtime_ets("exec-456", [
        initial_registers: %{r1: 42},
        enable_checkpoints: true
      ])
  """
  @spec start_runtime_ets(String.t(), keyword()) :: DynamicSupervisor.on_start_child()
  @doc """
  Starts runtime ets given execution id.

    iex> PVM.ExecutionSupervisor.start_runtime_ets("id_1", arg_1)
    result

    iex> PVM.ExecutionSupervisor.start_runtime_ets("id_2", arg_2)
    result

    iex> PVM.ExecutionSupervisor.start_runtime_ets("id_3", arg_3)
    result
  """
  def start_runtime_ets(execution_id, opts \\ []) do
    child_spec = %{
      id: {:runtime_ets, execution_id},
      start: {PVM.RuntimeETS, :start_link, [execution_id, opts]},
      restart: :transient
    }

    case DynamicSupervisor.start_child(PVM.RuntimeETSSupervisor, child_spec) do
      {:ok, pid} = success ->
        Logger.info("Started PVM RuntimeETS process",
          execution_id: execution_id,
          pid: pid,
          opts: opts
        )

        :telemetry.execute(@child_start_event, %{system_time: System.system_time()}, %{
          child_id: {:runtime_ets, execution_id},
          restart_type: :dynamic
        })

        success

      {:error, reason} = error ->
        Logger.error("Failed to start PVM RuntimeETS process",
          execution_id: execution_id,
          reason: reason
        )
        error
    end
  end

  @doc """
  Stops a RuntimeETS process by execution ID.

  ## Examples

      :ok = PVM.ExecutionSupervisor.stop_runtime_ets("exec-123")
  """
  @spec stop_runtime_ets(String.t()) :: :ok | {:error, term()}
  @doc """
  Stops runtime ets given execution id.

    iex> PVM.ExecutionSupervisor.stop_runtime_ets("id_1")
    result

    iex> PVM.ExecutionSupervisor.stop_runtime_ets("id_2")
    result

    iex> PVM.ExecutionSupervisor.stop_runtime_ets("id_3")
    result
  """
  def stop_runtime_ets(execution_id) do
    case Registry.lookup(PVM.ExecutionRegistry, {:runtime_ets, execution_id}) do
      [{pid, _}] when is_pid(pid) ->
        case DynamicSupervisor.terminate_child(PVM.RuntimeETSSupervisor, pid) do
          :ok ->
            Logger.info("Stopped PVM RuntimeETS process",
              execution_id: execution_id,
              pid: pid
            )

            :telemetry.execute(@child_terminate_event, %{system_time: System.system_time()}, %{
              child_id: {:runtime_ets, execution_id},
              reason: :manual_stop
            })

            :ok

          {:error, reason} = error ->
            Logger.error("Failed to stop PVM RuntimeETS process",
              execution_id: execution_id,
              pid: pid,
              reason: reason
            )
            error
        end

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Lists all running RuntimeETS processes.

  ## Examples

      runtime_processes = PVM.ExecutionSupervisor.list_runtime_ets()
      # [
      #   %{execution_id: "exec-123", pid: #PID<0.456.0>, stats: %{...}},
      #   %{execution_id: "exec-456", pid: #PID<0.789.0>, stats: %{...}}
      # ]
  """
  @spec list_runtime_ets() :: [%{execution_id: String.t(), pid: pid(), stats: map()}]
  def list_runtime_ets do
    # Get all RuntimeETS registrations
    # Match pattern: {key, pid, value} where key is {:runtime_ets, execution_id}
    Registry.select(PVM.ExecutionRegistry, [
      {{{:runtime_ets, :"$1"}, :"$2", :_}, [], [{{:"$1", :"$2"}}]}
    ])
    |> Enum.map(fn {execution_id, pid} ->
      stats = try do
        PVM.RuntimeETS.get_stats(execution_id)
      catch
        :exit, _ -> %{error: :process_not_responding}
      end

      %{
        execution_id: execution_id,
        pid: pid,
        stats: stats
      }
    end)
  end

  @doc """
  Gets comprehensive health status including RuntimeETS processes.

  ## Examples

      health = PVM.ExecutionSupervisor.detailed_health_check()
      # %{
      #   supervisor_health: %{status: :healthy, ...},
      #   runtime_ets_health: %{
      #     total_processes: 3,
      #     healthy_processes: 3,
      #     total_operations: 15000,
      #     avg_operations_per_process: 5000
      #   }
      # }
  """
  @spec detailed_health_check() :: map()
  def detailed_health_check do
    supervisor_health = health_check()
    runtime_ets_processes = list_runtime_ets()

    healthy_runtime_processes = Enum.count(runtime_ets_processes, fn proc ->
      case proc.stats do
        %{error: _} -> false
        stats when is_map(stats) -> true
        _ -> false
      end
    end)

    total_operations = runtime_ets_processes
      |> Enum.map(fn proc ->
        case proc.stats do
          %{operation_count: count} -> count
          _ -> 0
        end
      end)
      |> Enum.sum()

    avg_operations = if runtime_ets_processes != [] do
      div(total_operations, length(runtime_ets_processes))
    else
      0
    end

    runtime_ets_health = %{
      total_processes: length(runtime_ets_processes),
      healthy_processes: healthy_runtime_processes,
      total_operations: total_operations,
      avg_operations_per_process: avg_operations
    }

    %{
      supervisor_health: supervisor_health,
      runtime_ets_health: runtime_ets_health,
      detailed_processes: runtime_ets_processes
    }
  end

  # ============================================================================
  # RESTART AND UPTIME TRACKING
  # ============================================================================

  @ets_table :pvm_execution_supervisor_metrics
  @restart_counter_key :total_restarts
  @start_time_key :supervisor_start_time

  @doc false
  # Initialize the ETS table for tracking supervisor metrics
  # Called during supervisor initialization
  def init_metrics_tracking do
    # Create ETS table if it doesn't exist
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [:set, :named_table, :public])
        # Initialize start time
        :ets.insert(@ets_table, {@start_time_key, System.monotonic_time(:second)})
        # Initialize restart counter
        :ets.insert(@ets_table, {@restart_counter_key, 0})
        :ok

      _table ->
        :ok
    end
  end

  @doc false
  # Get the restart count from ETS tracking
  defp get_restart_count_from_ets do
    case :ets.whereis(@ets_table) do
      :undefined ->
        # Table doesn't exist, initialize it
        init_metrics_tracking()
        0

      _table ->
        case :ets.lookup(@ets_table, @restart_counter_key) do
          [{@restart_counter_key, count}] -> count
          [] -> 0
        end
    end
  end

  @doc false
  # Get uptime in seconds from supervisor start time
  defp get_uptime_seconds do
    case :ets.whereis(@ets_table) do
      :undefined ->
        init_metrics_tracking()
        0

      _table ->
        case :ets.lookup(@ets_table, @start_time_key) do
          [{@start_time_key, start_time}] ->
            current_time = System.monotonic_time(:second)
            max(0, current_time - start_time)

          [] ->
            0
        end
    end
  end

  @doc """
  Increment the restart counter.
  Called by child process restart handlers to track restarts.
  """
  @spec increment_restart_count() :: :ok
  def increment_restart_count do
    case :ets.whereis(@ets_table) do
      :undefined ->
        init_metrics_tracking()
        :ets.update_counter(@ets_table, @restart_counter_key, 1)

      _table ->
        :ets.update_counter(@ets_table, @restart_counter_key, 1)
    end

    :ok
  rescue
    ArgumentError ->
      # Counter doesn't exist, initialize it
      init_metrics_tracking()
      :ok
  end

  @doc """
  Reset supervisor metrics.
  Useful for testing or after major system recovery.
  """
  @spec reset_metrics() :: :ok
  def reset_metrics do
    case :ets.whereis(@ets_table) do
      :undefined ->
        init_metrics_tracking()

      _table ->
        :ets.insert(@ets_table, {@start_time_key, System.monotonic_time(:second)})
        :ets.insert(@ets_table, {@restart_counter_key, 0})
    end

    :ok
  end

  @doc """
  Get all supervisor metrics as a map.
  """
  @spec get_metrics() :: map()
  def get_metrics do
    %{
      restart_count: get_restart_count_from_ets(),
      uptime_seconds: get_uptime_seconds(),
      started_at: get_start_timestamp()
    }
  end

  defp get_start_timestamp do
    case :ets.whereis(@ets_table) do
      :undefined ->
        nil

      _table ->
        case :ets.lookup(@ets_table, @start_time_key) do
          [{@start_time_key, monotonic_start}] ->
            # Convert monotonic time to wall clock time (approximate)
            current_mono = System.monotonic_time(:second)
            uptime = current_mono - monotonic_start
            DateTime.utc_now() |> DateTime.add(-uptime, :second)

          [] ->
            nil
        end
    end
  end
end
