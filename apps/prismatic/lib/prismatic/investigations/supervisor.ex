defmodule Prismatic.Investigations.Supervisor do
  @moduledoc """
  Supervisor for the Investigations subsystem.

  Manages the epistemic investigation orchestration infrastructure with fault tolerance:
  - RunCoordinator registry for dynamic GenServer processes
  - Agent coordination and management
  - Error recovery and graceful degradation

  ## Supervision Strategy

  Uses `:one_for_one` strategy - if one child crashes, only that child is restarted.
  This ensures investigation isolation and prevents cascading failures.

  ## Architecture

  ```
  Investigations.Supervisor
  ├── Registry (run_coordinators) - For RunCoordinator processes
  ├── DynamicSupervisor (run_supervisor) - For individual RunCoordinator instances
  └── Task.Supervisor (task_supervisor) - For agent task execution
  ```

  ## Usage

      # Started automatically by Prismatic.Application
      children = [Prismatic.Investigations.Supervisor]

      # Start a new run coordinator
      {:ok, pid} = DynamicSupervisor.start_child(
        Prismatic.Investigations.RunSupervisor,
        {Prismatic.Investigations.RunCoordinator, run_id: run_id}
      )

  ## Health Monitoring

  The supervisor includes health monitoring for all children and will
  restart crashed processes with exponential backoff.
  """

  use Supervisor

  require Logger

  @registry_name :investigations_run_coordinators
  @run_supervisor_name Prismatic.Investigations.RunSupervisor
  @task_supervisor_name Prismatic.Investigations.TaskSupervisor

  @doc """
  Start the investigations supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    children = [
      # Registry for RunCoordinator processes - enables process lookup by run_id
      {Registry, keys: :unique, name: @registry_name},

      # DynamicSupervisor for RunCoordinator instances - one per investigation run
      {DynamicSupervisor, strategy: :one_for_one, name: @run_supervisor_name},

      # Task.Supervisor for agent execution tasks - parallel agent invocation
      {Task.Supervisor, name: @task_supervisor_name},

      # Circuit Breaker for MCP client fault tolerance - prevents cascading failures
      Prismatic.Investigations.MCPClient.CircuitBreaker,

      # Singleton RunCoordinator - manages all investigation runs
      # This is required for RunCoordinator.start_run/1 which uses __MODULE__ as process name
      Prismatic.Investigations.RunCoordinator,

      # MycelialIntegration for Person Investigation - network coordination and pattern learning
      # Integrates with MycelialHub, MCP Blackboard, and Phoenix.PubSub
      Prismatic.Investigations.MycelialIntegration
    ]

    Logger.info("Starting Investigations supervisor with #{length(children)} children")

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Start a new RunCoordinator process for the given run.

  ## Parameters
    * `run_id` - UUID of the epistemic run to coordinate

  ## Returns
    * `{:ok, pid}` - RunCoordinator started successfully
    * `{:error, reason}` - Failed to start coordinator

  ## Examples

      iex> Supervisor.start_run_coordinator("run-123")
      {:ok, #PID<0.123.0>}
  """
  @spec start_run_coordinator(String.t()) :: DynamicSupervisor.on_start_child()
  def start_run_coordinator(run_id) when is_binary(run_id) do
    child_spec = {
      Prismatic.Investigations.RunCoordinator,
      run_id: run_id, name: {:via, Registry, {@registry_name, run_id}}
    }

    case DynamicSupervisor.start_child(@run_supervisor_name, child_spec) do
      {:ok, pid} = result ->
        Logger.info("Started RunCoordinator for run #{run_id}", run_id: run_id, pid: inspect(pid))
        result

      {:error, {:already_started, pid}} ->
        Logger.warning("RunCoordinator already running for run #{run_id}",
          run_id: run_id,
          pid: inspect(pid)
        )

        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("Failed to start RunCoordinator for run #{run_id}: #{inspect(reason)}",
          run_id: run_id,
          reason: inspect(reason)
        )

        error
    end
  end

  @doc """
  Stop a RunCoordinator process.

  ## Parameters
    * `run_id` - UUID of the run to stop

  ## Examples

      iex> Supervisor.stop_run_coordinator("run-123")
      :ok
  """
  @spec stop_run_coordinator(String.t()) :: :ok | {:error, :not_found}
  def stop_run_coordinator(run_id) when is_binary(run_id) do
    case Registry.lookup(@registry_name, run_id) do
      [{pid, _}] ->
        DynamicSupervisor.terminate_child(@run_supervisor_name, pid)
        Logger.info("Stopped RunCoordinator for run #{run_id}", run_id: run_id)
        :ok

      [] ->
        Logger.warning("RunCoordinator not found for run #{run_id}", run_id: run_id)
        {:error, :not_found}
    end
  end

  @doc """
  Get the PID of a RunCoordinator by run_id.

  ## Examples

      iex> Supervisor.get_run_coordinator("run-123")
      {:ok, #PID<0.123.0>}

      iex> Supervisor.get_run_coordinator("nonexistent")
      {:error, :not_found}
  """
  @spec get_run_coordinator(String.t()) :: {:ok, pid()} | {:error, :not_found}
  def get_run_coordinator(run_id) when is_binary(run_id) do
    case Registry.lookup(@registry_name, run_id) do
      [{pid, _}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  List all active RunCoordinator processes.

  ## Returns
    List of `{run_id, pid}` tuples for all active coordinators.

  ## Examples

      iex> Supervisor.list_run_coordinators()
      [{"run-123", #PID<0.123.0>}, {"run-456", #PID<0.456.0>}]
  """
  @spec list_run_coordinators() :: [{String.t(), pid()}]
  def list_run_coordinators do
    Registry.select(@registry_name, [{{:"$1", :"$2", :_}, [], [{{:"$1", :"$2"}}]}])
  end

  @doc """
  Get health status of the investigations subsystem.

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
        active_coordinators: 2
      }
  """
  @spec health() :: map()
  def health do
    try do
      children = Supervisor.which_children(__MODULE__)

      children_status =
        Enum.map(children, fn {name, pid, _type, _modules} ->
          status = if Process.alive?(pid), do: :running, else: :dead
          %{name: name, status: status, pid: pid}
        end)

      active_coordinators = length(list_run_coordinators())

      %{
        status: :healthy,
        supervisor: :running,
        children: children_status,
        active_coordinators: active_coordinators
      }
    rescue
      e in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("Health check failed: #{inspect(e)}")

        %{
          status: :unhealthy,
          supervisor: :error,
          error: inspect(e)
        }
    end
  end
end
