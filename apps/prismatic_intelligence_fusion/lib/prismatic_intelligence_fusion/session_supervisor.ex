defmodule PrismaticIntelligenceFusion.SessionSupervisor do
  @moduledoc """
  Dynamic supervisor for intelligence fusion session coordinator processes.

  This supervisor manages the lifecycle of SessionCoordinator processes,
  providing fault tolerance and automatic restarts for session processes
  that crash or encounter errors.

  ## Features

  * **Dynamic Child Management**: Start/stop session coordinators on demand
  * **Fault Tolerance**: Automatic restart of failed session processes
  * **Resource Limits**: Configurable max children and restart intensity
  * **Graceful Shutdown**: Orderly termination of all active sessions

  ## Supervision Strategy

  Uses `:one_for_one` strategy where each session coordinator is independent.
  If a session crashes, only that session is restarted, not affecting others.

  ## Configuration

  * **Max Children**: 100 concurrent sessions (configurable)
  * **Max Restarts**: 5 restarts per 60 seconds per child
  * **Shutdown Timeout**: 30 seconds for graceful session termination
  """

  use DynamicSupervisor

  alias PrismaticIntelligenceFusion.SessionCoordinator

  require Logger

  @max_children 100
  @max_restarts 5
  @max_seconds 60
  @shutdown_timeout 30_000

  @doc """
  Start the session supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    DynamicSupervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start a new session coordinator process under supervision.

  ## Parameters
  * `entity` - Entity map with `:type` and `:identifier`
  * `session_id` - UUID string for the session

  ## Returns
  * `{:ok, pid}` - Session coordinator started successfully
  * `{:error, reason}` - Failed to start session coordinator
  """
  @spec start_session_coordinator(map(), String.t()) :: DynamicSupervisor.on_start_child()
  def start_session_coordinator(entity, session_id) do
    child_spec = %{
      id: session_id,
      start: {SessionCoordinator, :start_link, [[entity: entity, session_id: session_id]]},
      restart: :temporary,
      shutdown: @shutdown_timeout,
      type: :worker
    }

    case DynamicSupervisor.start_child(__MODULE__, child_spec) do
      {:ok, pid} ->
        Logger.info("Started session coordinator: #{session_id}")
        {:ok, pid}

      {:error, {:already_started, pid}} ->
        Logger.warning("Session coordinator already started: #{session_id}")
        {:ok, pid}

      {:error, :max_children} ->
        Logger.error("Cannot start session coordinator - max children reached: #{@max_children}")
        {:error, :max_children}

      {:error, reason} = error ->
        Logger.error("Failed to start session coordinator #{session_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Stop a session coordinator process.

  ## Parameters
  * `session_id` - UUID string identifying the session

  ## Returns
  * `:ok` - Session coordinator stopped successfully
  * `{:error, :not_found}` - Session coordinator not found
  """
  @spec stop_session_coordinator(String.t()) :: :ok | {:error, :not_found}
  def stop_session_coordinator(session_id) do
    case find_child_by_id(session_id) do
      {:ok, pid} ->
        DynamicSupervisor.terminate_child(__MODULE__, pid)
        Logger.info("Stopped session coordinator: #{session_id}")
        :ok

      {:error, :not_found} = error ->
        Logger.debug("Session coordinator not found for termination: #{session_id}")
        error
    end
  end

  @doc """
  Get information about all supervised session coordinators.

  ## Returns
  * `{:ok, sessions}` - List of session information maps
  * `{:error, reason}` - Error retrieving session information

  Each session information map contains:
  * `:session_id` - Session UUID
  * `:pid` - Session coordinator PID
  * `:status` - Process status (`:restarting`, `:undefined`, or session status)
  * `:started_at` - Process start timestamp
  """
  @spec list_supervised_sessions() :: {:ok, [map()]} | {:error, any()}
  def list_supervised_sessions do
    try do
      children = DynamicSupervisor.which_children(__MODULE__)

      sessions =
        for {session_id, pid, :worker, [SessionCoordinator]} <- children do
          status =
            case pid do
              pid when is_pid(pid) ->
                case SessionCoordinator.get_state(pid) do
                  {:ok, state} -> Map.get(state, :status, :undefined)
                  {:error, _reason} -> :undefined
                end

              :restarting ->
                :restarting

              :undefined ->
                :undefined
            end

          %{
            session_id: session_id,
            pid: pid,
            status: status,
            started_at: get_process_start_time(pid)
          }
        end

      {:ok, sessions}
    rescue
      error ->
        Logger.error("Error listing supervised sessions: #{inspect(error)}")
        {:error, error}
    end
  end

  @doc """
  Get supervisor statistics and health information.

  ## Returns
  * `{:ok, stats}` - Supervisor statistics map
  * `{:error, reason}` - Error retrieving statistics

  Statistics include:
  * `:active_children` - Number of currently supervised processes
  * `:supervisors` - Number of supervisor processes (should be 0)
  * `:workers` - Number of worker processes (session coordinators)
  * `:specs` - Number of child specifications
  * `:restart_intensity` - Current restart intensity limits
  """
  @spec get_supervisor_stats() :: {:ok, map()} | {:error, any()}
  def get_supervisor_stats do
    try do
      count_info = DynamicSupervisor.count_children(__MODULE__)

      stats = %{
        active_children: Map.get(count_info, :active, 0),
        supervisors: Map.get(count_info, :supervisors, 0),
        workers: Map.get(count_info, :workers, 0),
        specs: Map.get(count_info, :specs, 0),
        restart_intensity: %{
          max_restarts: @max_restarts,
          max_seconds: @max_seconds
        },
        limits: %{
          max_children: @max_children,
          shutdown_timeout: @shutdown_timeout
        }
      }

      {:ok, stats}
    rescue
      error ->
        Logger.error("Error getting supervisor stats: #{inspect(error)}")
        {:error, error}
    end
  end

  # DynamicSupervisor Implementation

  @impl true
  def init(_opts) do
    Logger.info("Starting Intelligence Fusion Session Supervisor")

    strategy_opts = [
      strategy: :one_for_one,
      max_children: @max_children,
      max_restarts: @max_restarts,
      max_seconds: @max_seconds
    ]

    DynamicSupervisor.init(strategy_opts)
  end

  # Private helper functions

  @spec find_child_by_id(String.t()) :: {:ok, pid()} | {:error, :not_found}
  defp find_child_by_id(session_id) do
    children = DynamicSupervisor.which_children(__MODULE__)

    case Enum.find(children, fn {id, _pid, _type, _modules} -> id == session_id end) do
      {^session_id, pid, :worker, [SessionCoordinator]} when is_pid(pid) ->
        {:ok, pid}

      {^session_id, :restarting, :worker, [SessionCoordinator]} ->
        {:error, :restarting}

      {^session_id, :undefined, :worker, [SessionCoordinator]} ->
        {:error, :not_found}

      nil ->
        {:error, :not_found}
    end
  end

  @spec get_process_start_time(pid() | atom()) :: DateTime.t() | nil
  defp get_process_start_time(pid) when is_pid(pid) do
    case Process.info(pid, :dictionary) do
      {:dictionary, dict} ->
        # Try to get start time from process dictionary
        case Keyword.get(dict, :started_at) do
          %DateTime{} = dt -> dt
          _ -> nil
        end

      nil ->
        nil
    end
  end

  defp get_process_start_time(_), do: nil
end
