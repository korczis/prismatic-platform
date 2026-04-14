defmodule PrismaticOsintCore.Investigation.Supervisor do
  @moduledoc """
  OTP Supervisor for the OSINT Investigation subsystem.

  This supervisor manages the investigation orchestration infrastructure with fault tolerance,
  providing a hierarchical supervision tree for dynamic investigation processes.

  ## Purpose

  The Investigation Supervisor provides:
  - **Process supervision**: Automatic restart of crashed investigation processes
  - **Dynamic investigations**: Support for concurrent investigation instances
  - **Registry-based lookup**: Find investigation processes by ID
  - **Task supervision**: Managed async source execution
  - **Health monitoring**: System health checks and status reporting

  ## Supervision Strategy

  Uses `:one_for_one` strategy - if one child crashes, only that child is restarted.
  This ensures investigation isolation and prevents cascading failures.

  ## Architecture

  ```
  Investigation.Supervisor
  ├── Registry (investigation_registry) - For investigation process lookup by ID
  ├── DynamicSupervisor (investigation_dynamic) - For individual investigation instances
  ├── Task.Supervisor (investigation_tasks) - For source execution tasks
  └── RateLimiter.Registry - For rate limiter process discovery
  ```

  ## Usage

  The supervisor is automatically started when adding to your application supervision tree:

      # In your Application module
      children = [
        PrismaticOsintCore.Investigation.Supervisor
      ]

  ### Starting Investigations

      # Start a new investigation coordinator
      {:ok, pid} = Supervisor.start_investigation("john@example.com",
        target_type: :email,
        strategy: :comprehensive
      )

      # Find investigation by ID
      {:ok, pid} = Supervisor.get_investigation("inv-abc-123")

  ### Stopping Investigations

      # Gracefully stop an investigation
      :ok = Supervisor.stop_investigation("inv-abc-123")

  ## Health Monitoring

  The supervisor includes health monitoring for all children:

      status = Supervisor.health()
      # => %{
      #   status: :healthy,
      #   supervisor: :running,
      #   children: [...],
      #   active_investigations: 5
      # }

  ## Configuration

  Configuration options in `config/config.exs`:

      config :prismatic_osint_core, PrismaticOsintCore.Investigation.Supervisor,
        max_concurrent_investigations: 100,
        investigation_timeout: :timer.hours(1),
        task_pool_size: 50

  ## Telemetry Events

  - `[:prismatic_osint, :investigation, :supervisor, :started]` - Supervisor started
  - `[:prismatic_osint, :investigation, :supervisor, :child_started]` - Investigation started
  - `[:prismatic_osint, :investigation, :supervisor, :child_stopped]` - Investigation stopped
  - `[:prismatic_osint, :investigation, :supervisor, :health_check]` - Health check performed

  ## Error Recovery

  - Individual investigation failures do not affect other investigations
  - Crashed investigations are automatically restarted (if configured as :permanent)
  - Task failures are isolated and logged
  - Registry maintains consistency across restarts
  """

  use Supervisor

  require Logger

  alias PrismaticOsintCore.Investigation.Orchestrator

  # =============================================================================
  # Type Definitions
  # =============================================================================

  @typedoc "Investigation identifier"
  @type investigation_id :: String.t()

  @typedoc "Supervisor health status"
  @type health_status :: %{
          status: :healthy | :degraded | :unhealthy,
          supervisor: :running | :stopped | :error,
          children: [child_status()],
          active_investigations: non_neg_integer()
        }

  @typedoc "Individual child process status"
  @type child_status :: %{
          name: atom() | tuple(),
          status: :running | :dead | :restarting,
          pid: pid() | :undefined
        }

  # =============================================================================
  # Registry and Supervisor Names
  # =============================================================================

  @registry_name :osint_investigation_registry
  @dynamic_supervisor_name PrismaticOsintCore.Investigation.DynamicSupervisor
  @task_supervisor_name PrismaticOsintCore.Investigation.TaskSupervisor

  # =============================================================================
  # Public API
  # =============================================================================

  @doc """
  Start the investigation supervisor.

  ## Options

  - `:name` - Custom supervisor name. Default: `#{__MODULE__}`
  - `:max_concurrent_investigations` - Maximum concurrent investigations. Default: 100
  - `:task_pool_size` - Size of task supervisor pool. Default: 50

  ## Returns

  - `{:ok, pid}` - Supervisor started successfully
  - `{:error, reason}` - Failed to start supervisor

  ## Examples

      iex> {:ok, pid} = Supervisor.start_link()
      {:ok, #PID<0.123.0>}

      iex> {:ok, pid} = Supervisor.start_link(name: MyApp.InvestigationSupervisor)
      {:ok, #PID<0.124.0>}
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Start a new investigation process.

  Creates a new Orchestrator process under the dynamic supervisor, registered
  with the investigation registry for lookup by ID.

  ## Parameters

  - `target` - The target to investigate (email, domain, etc.)
  - `opts` - Investigation options (passed to Orchestrator.new/2)

  ## Options

  - `:target_type` - Type of target (`:email`, `:domain`, etc.)
  - `:strategy` - Investigation strategy (`:quick`, `:standard`, `:comprehensive`)
  - `:sources` - List of source modules to use
  - `:max_concurrency` - Maximum concurrent source queries
  - `:timeout` - Per-source timeout

  ## Returns

  - `{:ok, investigation_id}` - Investigation started successfully
  - `{:error, :max_investigations_reached}` - Too many concurrent investigations
  - `{:error, reason}` - Failed to start investigation

  ## Examples

      iex> {:ok, id} = Supervisor.start_investigation("john@example.com", target_type: :email)
      {:ok, "inv-abc-123-def"}

      iex> {:ok, id} = Supervisor.start_investigation("example.com",
      ...>   target_type: :domain,
      ...>   strategy: :comprehensive,
      ...>   sources: [MyApp.Sources.DNS, MyApp.Sources.WHOIS]
      ...> )
      {:ok, "inv-xyz-789-uvw"}
  """
  @spec start_investigation(String.t(), keyword()) ::
          {:ok, investigation_id()} | {:error, term()}
  def start_investigation(target, opts \\ []) when is_binary(target) do
    # Create investigation struct
    investigation = Orchestrator.new(target, opts)
    investigation_id = investigation.id

    # Add sources if provided
    investigation =
      case Keyword.get(opts, :sources) do
        nil -> investigation
        sources when is_list(sources) -> Orchestrator.add_sources(investigation, sources)
      end

    # Create child spec with registry name
    child_spec = %{
      id: investigation_id,
      start:
        {Orchestrator, :start_link,
         [
           [
             name: {:via, Registry, {@registry_name, investigation_id}},
             investigation: investigation
           ]
         ]},
      type: :worker,
      restart: :temporary
    }

    case DynamicSupervisor.start_child(@dynamic_supervisor_name, child_spec) do
      {:ok, _pid} ->
        Logger.info("Started investigation #{investigation_id} for target: #{target}",
          investigation_id: investigation_id,
          target: target,
          target_type: Keyword.get(opts, :target_type)
        )

        emit_child_started(investigation_id, target)
        {:ok, investigation_id}

      {:error, {:already_started, _pid}} ->
        Logger.warning("Investigation already exists: #{investigation_id}",
          investigation_id: investigation_id
        )

        {:ok, investigation_id}

      {:error, reason} = error ->
        Logger.error("Failed to start investigation: #{inspect(reason)}",
          investigation_id: investigation_id,
          target: target,
          reason: inspect(reason)
        )

        error
    end
  end

  @doc """
  Stop a running investigation.

  Gracefully terminates the investigation process and cleans up resources.

  ## Parameters

  - `investigation_id` - The ID of the investigation to stop

  ## Returns

  - `:ok` - Investigation stopped successfully
  - `{:error, :not_found}` - Investigation not found

  ## Examples

      iex> :ok = Supervisor.stop_investigation("inv-abc-123")

      iex> Supervisor.stop_investigation("nonexistent")
      {:error, :not_found}
  """
  @spec stop_investigation(investigation_id()) :: :ok | {:error, :not_found}
  def stop_investigation(investigation_id) when is_binary(investigation_id) do
    case Registry.lookup(@registry_name, investigation_id) do
      [{pid, _}] ->
        DynamicSupervisor.terminate_child(@dynamic_supervisor_name, pid)

        Logger.info("Stopped investigation: #{investigation_id}",
          investigation_id: investigation_id
        )

        emit_child_stopped(investigation_id)
        :ok

      [] ->
        Logger.warning("Investigation not found: #{investigation_id}",
          investigation_id: investigation_id
        )

        {:error, :not_found}
    end
  end

  @doc """
  Get the PID of an investigation by ID.

  ## Parameters

  - `investigation_id` - The ID of the investigation

  ## Returns

  - `{:ok, pid}` - Investigation found
  - `{:error, :not_found}` - Investigation not found

  ## Examples

      iex> {:ok, pid} = Supervisor.get_investigation("inv-abc-123")
      {:ok, #PID<0.456.0>}

      iex> Supervisor.get_investigation("nonexistent")
      {:error, :not_found}
  """
  @spec get_investigation(investigation_id()) :: {:ok, pid()} | {:error, :not_found}
  def get_investigation(investigation_id) when is_binary(investigation_id) do
    case Registry.lookup(@registry_name, investigation_id) do
      [{pid, _}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  List all active investigation IDs.

  ## Returns

  List of `{investigation_id, pid}` tuples for all active investigations.

  ## Examples

      iex> Supervisor.list_investigations()
      [{"inv-abc-123", #PID<0.123.0>}, {"inv-def-456", #PID<0.456.0>}]
  """
  @spec list_investigations() :: [{investigation_id(), pid()}]
  def list_investigations do
    Registry.select(@registry_name, [{{:"$1", :"$2", :_}, [], [{{:"$1", :"$2"}}]}])
  end

  @doc """
  Get the count of active investigations.

  ## Returns

  Number of currently active investigations.

  ## Examples

      iex> Supervisor.investigation_count()
      5
  """
  @spec investigation_count() :: non_neg_integer()
  def investigation_count do
    length(list_investigations())
  end

  @doc """
  Execute a task under the task supervisor.

  This is useful for running source queries with supervision and timeout handling.

  ## Parameters

  - `fun` - The function to execute

  ## Options

  - `:timeout` - Task timeout in milliseconds. Default: 30_000

  ## Returns

  - `{:ok, result}` - Task completed successfully
  - `{:error, :timeout}` - Task timed out
  - `{:error, reason}` - Task failed

  ## Examples

      iex> {:ok, result} = Supervisor.async_task(fn -> expensive_operation() end)
      {:ok, :some_result}

      iex> Supervisor.async_task(fn -> slow_operation() end, timeout: 1000)
      {:error, :timeout}
  """
  @spec async_task((-> term()), keyword()) :: {:ok, term()} | {:error, term()}
  def async_task(fun, opts \\ []) when is_function(fun, 0) do
    timeout = Keyword.get(opts, :timeout, 30_000)

    task = Task.Supervisor.async_nolink(@task_supervisor_name, fun)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} ->
        {:ok, result}

      {:exit, reason} ->
        Logger.warning("Task exited with reason: #{inspect(reason)}")
        {:error, reason}

      nil ->
        Logger.warning("Task timed out after #{timeout}ms")
        {:error, :timeout}
    end
  end

  @doc """
  Get health status of the investigation subsystem.

  Performs health checks on all children and returns aggregate status.

  ## Returns

  Health status map with supervisor and children status.

  ## Examples

      iex> Supervisor.health()
      %{
        status: :healthy,
        supervisor: :running,
        children: [
          %{name: Registry, status: :running, pid: #PID<0.100.0>},
          %{name: DynamicSupervisor, status: :running, pid: #PID<0.101.0>},
          %{name: Task.Supervisor, status: :running, pid: #PID<0.102.0>}
        ],
        active_investigations: 5
      }
  """
  @spec health() :: health_status()
  def health do
    try do
      children = Supervisor.which_children(__MODULE__)

      children_status =
        Enum.map(children, fn {name, pid, _type, _modules} ->
          status =
            cond do
              pid == :restarting -> :restarting
              is_pid(pid) and Process.alive?(pid) -> :running
              true -> :dead
            end

          %{name: name, status: status, pid: pid}
        end)

      # Check if all critical children are running
      all_running = Enum.all?(children_status, &(&1.status == :running))

      status =
        cond do
          all_running -> :healthy
          Enum.any?(children_status, &(&1.status == :dead)) -> :unhealthy
          true -> :degraded
        end

      active_investigations = investigation_count()

      # Emit health check telemetry
      emit_health_check(status, active_investigations)

      %{
        status: status,
        supervisor: :running,
        children: children_status,
        active_investigations: active_investigations
      }
    rescue
      e in [RuntimeError, ArgumentError, FunctionClauseError, MatchError, KeyError, ErlangError] ->
        Logger.error("Health check failed: #{inspect(e)}")

        %{
          status: :unhealthy,
          supervisor: :error,
          children: [],
          active_investigations: 0,
          error: inspect(e)
        }
    end
  end

  @doc """
  Check if the supervisor is healthy.

  ## Returns

  - `true` if supervisor and all children are running
  - `false` otherwise

  ## Examples

      iex> Supervisor.healthy?()
      true
  """
  @spec healthy?() :: boolean()
  def healthy? do
    health().status == :healthy
  end

  # =============================================================================
  # Supervisor Callbacks
  # =============================================================================

  @impl Supervisor
  def init(opts) do
    # Get configuration
    max_restarts = Keyword.get(opts, :max_restarts, 10)
    max_seconds = Keyword.get(opts, :max_seconds, 5)

    children = [
      # Registry for investigation process lookup - enables process discovery by ID
      {Registry, keys: :unique, name: @registry_name},

      # Registry for rate limiter processes
      {Registry, keys: :unique, name: PrismaticOsintCore.RateLimiter.Registry},

      # DynamicSupervisor for investigation instances - one per active investigation
      {DynamicSupervisor, strategy: :one_for_one, name: @dynamic_supervisor_name},

      # Task.Supervisor for source execution tasks - parallel source querying
      {Task.Supervisor, name: @task_supervisor_name}
    ]

    Logger.debug(
      "Starting Investigation supervisor with #{length(children)} children",
      children: Enum.map(children, fn {mod, _} -> mod end)
    )

    # Emit supervisor started telemetry
    emit_supervisor_started()

    Supervisor.init(children,
      strategy: :one_for_one,
      max_restarts: max_restarts,
      max_seconds: max_seconds
    )
  end

  # =============================================================================
  # Telemetry Functions
  # =============================================================================

  defp emit_supervisor_started do
    :telemetry.execute(
      [:prismatic_osint, :investigation, :supervisor, :started],
      %{system_time: System.system_time()},
      %{}
    )
  end

  defp emit_child_started(investigation_id, target) do
    :telemetry.execute(
      [:prismatic_osint, :investigation, :supervisor, :child_started],
      %{system_time: System.system_time()},
      %{investigation_id: investigation_id, target: target}
    )
  end

  defp emit_child_stopped(investigation_id) do
    :telemetry.execute(
      [:prismatic_osint, :investigation, :supervisor, :child_stopped],
      %{system_time: System.system_time()},
      %{investigation_id: investigation_id}
    )
  end

  defp emit_health_check(status, active_investigations) do
    :telemetry.execute(
      [:prismatic_osint, :investigation, :supervisor, :health_check],
      %{active_investigations: active_investigations},
      %{status: status}
    )
  end

  # =============================================================================
  # Child Spec for Supervision
  # =============================================================================

  @doc """
  Returns a child specification for supervision tree integration.

  This enables the Investigation.Supervisor to be added to parent supervision trees.

  ## Examples

      # In Application module
      children = [
        PrismaticOsintCore.Investigation.Supervisor
      ]

      # With options
      children = [
        {PrismaticOsintCore.Investigation.Supervisor, max_restarts: 5}
      ]
  """
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :supervisor,
      restart: :permanent
    }
  end
end
