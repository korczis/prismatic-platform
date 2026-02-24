defmodule PrismaticWeb.Realtime.Supervisor do
  @moduledoc """
  Supervisor for real-time synchronization components.

  Manages the supervision tree for all real-time state synchronization
  components with proper fault tolerance and restart strategies.

  ## Supervision Tree

  ```
  PrismaticWeb.Realtime.Supervisor
  ├── StateSync (GenServer)          - Centralized state management
  ├── WebSocketCoordinator (GenServer) - WebSocket connection management
  ├── EventBroadcaster (GenServer)   - Event broadcasting system
  └── Registry (Registry)            - Process registry for components
  ```

  ## Restart Strategy

  - **Strategy**: `:one_for_one` - Independent component failures
  - **Intensity**: 3 restarts per 5 seconds
  - **Shutdown**: 10 seconds for graceful shutdown

  ## Usage

      # Start the realtime supervisor
      {:ok, pid} = PrismaticWeb.Realtime.Supervisor.start_link([])

      # Get supervisor status
      status = PrismaticWeb.Realtime.Supervisor.get_status()
  """

  use Supervisor
  require Logger

  @name __MODULE__

  # Supervision strategy configuration
  @max_restarts 3
  @max_seconds 5
  @shutdown_timeout 10_000

  @doc """
  Start the real-time synchronization supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  Get the status of all supervised real-time components.
  """
  @spec get_status() :: map()
  def get_status do
    children = Supervisor.which_children(@name)

    status = %{
      supervisor_pid: self(),
      children_count: length(children),
      children: Enum.map(children, &format_child_status/1),
      uptime: get_supervisor_uptime(),
      restart_count: get_restart_count()
    }

    Logger.debug("[Realtime.Supervisor] Status requested", status: status)
    status
  end

  @doc """
  Restart a specific child component.

  ## Parameters

  - `child_id` - The ID of the child to restart

  ## Returns

  - `:ok` - Successfully restarted
  - `{:error, reason}` - Restart failed

  ## Examples

      # Restart the StateSync component
      :ok = PrismaticWeb.Realtime.Supervisor.restart_child(:state_sync)

      # Restart the WebSocketCoordinator
      :ok = PrismaticWeb.Realtime.Supervisor.restart_child(:websocket_coordinator)
  """
  @spec restart_child(atom()) :: :ok | {:error, term()}
  def restart_child(child_id) do
    case Supervisor.restart_child(@name, child_id) do
      {:ok, _pid} ->
        Logger.info("[Realtime.Supervisor] Child restarted successfully", child_id: child_id)
        :ok

      {:ok, _pid, _info} ->
        Logger.info("[Realtime.Supervisor] Child restarted with info", child_id: child_id)
        :ok

      {:error, :not_found} ->
        Logger.error("[Realtime.Supervisor] Child not found for restart", child_id: child_id)
        {:error, :not_found}

      {:error, :running} ->
        Logger.warning("[Realtime.Supervisor] Child already running", child_id: child_id)
        :ok

      {:error, reason} = error ->
        Logger.error("[Realtime.Supervisor] Failed to restart child",
          child_id: child_id,
          reason: reason
        )
        error
    end
  end

  @doc """
  Gracefully shutdown all real-time components.

  This ensures proper cleanup of WebSocket connections and state persistence.
  """
  @spec graceful_shutdown() :: :ok
  def graceful_shutdown do
    Logger.info("[Realtime.Supervisor] Starting graceful shutdown")

    # Get all running children
    children = Supervisor.which_children(@name)

    # Shutdown in reverse dependency order
    shutdown_order = [:event_broadcaster, :websocket_coordinator, :state_sync, :registry]

    Enum.each(shutdown_order, fn child_id ->
      case Enum.find(children, fn {id, _pid, _type, _modules} -> id == child_id end) do
        {_id, pid, _type, _modules} when is_pid(pid) ->
          Logger.info("[Realtime.Supervisor] Shutting down child", child_id: child_id, pid: pid)

          # Send graceful shutdown signal
          Process.exit(pid, :shutdown)

          # Wait for shutdown with timeout
          ref = Process.monitor(pid)
          receive do
            {:DOWN, ^ref, :process, ^pid, _reason} ->
              Logger.info("[Realtime.Supervisor] Child shutdown complete", child_id: child_id)
          after
            @shutdown_timeout ->
              Logger.warning("[Realtime.Supervisor] Child shutdown timeout, force killing",
                child_id: child_id
              )
              Process.exit(pid, :kill)
          end

        _ ->
          Logger.debug("[Realtime.Supervisor] Child not running, skipping", child_id: child_id)
      end
    end)

    Logger.info("[Realtime.Supervisor] Graceful shutdown complete")
    :ok
  end

  @doc """
  Get health check information for monitoring systems.
  """
  @spec health_check() :: %{status: atom(), details: map()}
  def health_check do
    try do
      children = Supervisor.which_children(@name)
      running_count = count_running_children(children)
      total_count = length(children)

      # Check if critical components are running
      critical_components = [:state_sync, :websocket_coordinator]
      critical_running = Enum.all?(critical_components, fn component ->
        case Enum.find(children, fn {id, _pid, _type, _modules} -> id == component end) do
          {_id, pid, _type, _modules} when is_pid(pid) -> Process.alive?(pid)
          _ -> false
        end
      end)

      status = if critical_running and running_count == total_count do
        :healthy
      else
        :degraded
      end

      %{
        status: status,
        details: %{
          children_running: running_count,
          children_total: total_count,
          critical_components_ok: critical_running,
          uptime_seconds: get_supervisor_uptime(),
          restart_count: get_restart_count()
        }
      }

    rescue
      error ->
        Logger.error("[Realtime.Supervisor] Health check failed", error: inspect(error))

        %{
          status: :unhealthy,
          details: %{
            error: inspect(error)
          }
        }
    end
  end

  # ============================================================================
  # Supervisor Callbacks
  # ============================================================================

  @impl Supervisor
  def init(opts) do
    # Log supervisor startup
    Logger.info("[Realtime.Supervisor] Starting real-time synchronization supervisor")

    children = [
      # Process registry for real-time components
      {Registry, keys: :unique, name: PrismaticWeb.Realtime.Registry},

      # Core state synchronization GenServer
      {PrismaticWeb.Realtime.StateSync, opts},

      # WebSocket connection coordinator
      {PrismaticWeb.Realtime.WebSocketCoordinator, opts},

      # Event broadcasting system
      {PrismaticWeb.Realtime.StateSync.EventBroadcaster, opts}
    ]

    # Configure supervision strategy
    opts = [
      strategy: :one_for_one,
      max_restarts: @max_restarts,
      max_seconds: @max_seconds,
      name: @name
    ]

    Logger.info("[Realtime.Supervisor] Supervision tree configured",
      children: length(children),
      strategy: :one_for_one,
      max_restarts: @max_restarts,
      max_seconds: @max_seconds
    )

    Supervisor.init(children, opts)
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec format_child_status({term(), pid() | :undefined, atom(), [module()] | :dynamic}) :: map()
  defp format_child_status({id, pid, type, modules}) do
    status = case pid do
      pid when is_pid(pid) ->
        if Process.alive?(pid) do
          :running
        else
          :dead
        end
      :undefined ->
        :not_started
      _ ->
        :unknown
    end

    %{
      id: id,
      pid: pid,
      type: type,
      modules: modules,
      status: status
    }
  end

  @spec count_running_children([tuple()]) :: non_neg_integer()
  defp count_running_children(children) do
    Enum.count(children, fn {_id, pid, _type, _modules} ->
      is_pid(pid) and Process.alive?(pid)
    end)
  end

  @spec get_supervisor_uptime() :: non_neg_integer()
  defp get_supervisor_uptime do
    # Get supervisor process info
    case Process.info(Process.whereis(@name), :dictionary) do
      {:dictionary, dict} ->
        start_time = Keyword.get(dict, :start_time, :erlang.monotonic_time(:second))
        :erlang.monotonic_time(:second) - start_time

      nil ->
        0
    end
  end

  @spec get_restart_count() :: non_neg_integer()
  defp get_restart_count do
    # Get restart count from supervisor state
    # This is a simplified implementation - in practice you might
    # want to track this more precisely
    case :sys.get_state(@name) do
      {_state, _specs, _children, _dynamics, _strategy, _intensity, restart_count, _max_seconds, _children_max} ->
        restart_count

      _ ->
        0
    end
  rescue
    _ -> 0
  end
end