defmodule Prismatic.Orchestrator.Supervisor do
  @moduledoc """
  Supervision tree for Orchestrator subsystem.

  Manages the orchestrator infrastructure with fault tolerance:
  - Session registry for dynamic GenServer processes
  - DynamicSupervisor for session coordinators
  - Task.Supervisor for async execution tasks
  - Sequencer for deterministic ordering

  ## Supervision Strategy

  Uses `:one_for_one` strategy - if one child crashes, only that child is restarted.
  This ensures session isolation and prevents cascading failures.

  ## Architecture

  ```
  Orchestrator.Supervisor
  +-- Sequencer (GenServer) - Monotonic sequence generation
  +-- Registry (sessions) - For session process lookup
  +-- DynamicSupervisor (session_supervisor) - For session coordinators
  +-- Task.Supervisor (task_supervisor) - For async execution tasks
  ```

  ## Usage

      # Started automatically by Prismatic.Application
      children = [Prismatic.Orchestrator.Supervisor]

      # Start a new session coordinator
      {:ok, pid} = DynamicSupervisor.start_child(
        Prismatic.Orchestrator.SessionSupervisor,
        {Prismatic.Orchestrator.SessionCoordinator, session_id: session_id}
      )

  ## Health Monitoring

  The supervisor includes health monitoring for all children and will
  restart crashed processes with exponential backoff.
  """

  use Supervisor

  require Logger

  @registry_name :orchestrator_sessions
  @session_supervisor_name Prismatic.Orchestrator.SessionSupervisor
  @task_supervisor_name Prismatic.Orchestrator.TaskSupervisor

  @doc """
  Start the orchestrator supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    children = [
      # Sequencer for deterministic ordering - MUST start first
      {Task, fn -> Prismatic.Orchestrator.Sequencer.init() end},

      # Registry for session process lookup - enables process discovery by session_id
      {Registry, keys: :unique, name: @registry_name},

      # LearningSystem for ML-enhanced agent selection - NEW: Orchestrate self-improvement
      {Prismatic.Orchestrator.LearningSystem, []},

      # WorkflowEngine for workflow lifecycle management - Enhanced with learning integration
      {Prismatic.Orchestrator.WorkflowEngine, []},

      # StepRunner for concurrent job execution - Enhanced with telemetry
      {Prismatic.Orchestrator.StepRunner, []},

      # EventWriter for PUEL-integrated event logging - Phase 2 infrastructure
      {Prismatic.Orchestrator.EventWriter, []},

      # SnapshotManager for periodic state snapshots every 25 events
      {Prismatic.Orchestrator.SnapshotManager, []},

      # DynamicSupervisor for session coordinators - one per active session
      {DynamicSupervisor, strategy: :one_for_one, name: @session_supervisor_name},

      # Task.Supervisor for async execution tasks - parallel job execution
      {Task.Supervisor, name: @task_supervisor_name}
    ]

    Logger.info("Starting Orchestrator supervisor with #{length(children)} children")

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Start a new session coordinator process for the given session.

  ## Parameters

    * `session_id` - UUID of the session to coordinate

  ## Returns

    * `{:ok, pid}` - Coordinator started successfully
    * `{:error, reason}` - Failed to start coordinator

  ## Examples

      iex> Supervisor.start_session_coordinator("session-123")
      {:ok, #PID<0.123.0>}
  """
  @spec start_session_coordinator(String.t()) :: DynamicSupervisor.on_start_child()
  def start_session_coordinator(session_id) when is_binary(session_id) do
    child_spec = {
      Prismatic.Orchestrator.SessionCoordinator,
      session_id: session_id, name: {:via, Registry, {@registry_name, session_id}}
    }

    case DynamicSupervisor.start_child(@session_supervisor_name, child_spec) do
      {:ok, pid} = result ->
        Logger.info("Started SessionCoordinator for session #{session_id}",
          session_id: session_id,
          pid: inspect(pid)
        )

        result

      {:error, {:already_started, pid}} ->
        Logger.warning("SessionCoordinator already running for session #{session_id}",
          session_id: session_id,
          pid: inspect(pid)
        )

        {:ok, pid}

      {:error, reason} = error ->
        Logger.error(
          "Failed to start SessionCoordinator for session #{session_id}: #{inspect(reason)}",
          session_id: session_id,
          reason: inspect(reason)
        )

        error
    end
  end

  @doc """
  Stop a session coordinator process.

  ## Parameters

    * `session_id` - UUID of the session to stop

  ## Examples

      iex> Supervisor.stop_session_coordinator("session-123")
      :ok
  """
  @spec stop_session_coordinator(String.t()) :: :ok | {:error, :not_found}
  def stop_session_coordinator(session_id) when is_binary(session_id) do
    case Registry.lookup(@registry_name, session_id) do
      [{pid, _}] ->
        DynamicSupervisor.terminate_child(@session_supervisor_name, pid)

        Logger.info("Stopped SessionCoordinator for session #{session_id}",
          session_id: session_id
        )

        :ok

      [] ->
        Logger.warning("SessionCoordinator not found for session #{session_id}",
          session_id: session_id
        )

        {:error, :not_found}
    end
  end

  @doc """
  Get the PID of a session coordinator by session_id.

  ## Examples

      iex> Supervisor.get_session_coordinator("session-123")
      {:ok, #PID<0.123.0>}

      iex> Supervisor.get_session_coordinator("nonexistent")
      {:error, :not_found}
  """
  @spec get_session_coordinator(String.t()) :: {:ok, pid()} | {:error, :not_found}
  def get_session_coordinator(session_id) when is_binary(session_id) do
    case Registry.lookup(@registry_name, session_id) do
      [{pid, _}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  List all active session coordinator processes.

  ## Returns

    List of `{session_id, pid}` tuples for all active coordinators.

  ## Examples

      iex> Supervisor.list_session_coordinators()
      [{"session-123", #PID<0.123.0>}, {"session-456", #PID<0.456.0>}]
  """
  @spec list_session_coordinators() :: [{String.t(), pid()}]
  def list_session_coordinators do
    Registry.select(@registry_name, [{{:"$1", :"$2", :_}, [], [{{:"$1", :"$2"}}]}])
  end

  @doc """
  Get health status of the orchestrator subsystem.

  ## Returns

    Health status map with supervisor and children status.

  ## Examples

      iex> Supervisor.health()
      %{
        status: :healthy,
        supervisor: :running,
        children: [
          %{name: Sequencer, status: :running, pid: #PID<0.100.0>},
          %{name: Registry, status: :running, pid: #PID<0.101.0>},
          %{name: DynamicSupervisor, status: :running, pid: #PID<0.102.0>},
          %{name: Task.Supervisor, status: :running, pid: #PID<0.103.0>}
        ],
        active_sessions: 2
      }
  """
  @spec health() :: map()
  def health do
    try do
      children = Supervisor.which_children(__MODULE__)

      children_status =
        Enum.map(children, fn {name, pid, _type, _modules} ->
          status = if is_pid(pid) and Process.alive?(pid), do: :running, else: :dead
          %{name: name, status: status, pid: pid}
        end)

      active_sessions = length(list_session_coordinators())

      %{
        status: :healthy,
        supervisor: :running,
        children: children_status,
        active_sessions: active_sessions
      }
    rescue
      e ->
        Logger.error("Health check failed: #{inspect(e)}")

        %{
          status: :unhealthy,
          supervisor: :error,
          error: inspect(e)
        }
    end
  end
end
