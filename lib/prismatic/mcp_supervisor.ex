defmodule Prismatic.McpSupervisor do
  @moduledoc """
  Robust MCP Server Supervisor with auto-restart and persistence capabilities.

  This supervisor ensures that MCP servers are always available and automatically
  restart on failures. It integrates with the existing MCP infrastructure and
  provides rock-solid reliability for the service deployment.

  Features:
  - Automatic MCP server restart on failure
  - Health monitoring with configurable intervals
  - Graceful shutdown handling
  - Integration with systemd/launchd services
  - Telemetry and monitoring hooks
  """

  use Supervisor
  require Logger

  alias Prismatic.MCP.Blackboard
  alias PrismaticClaude.Bridges.McpConnector
  alias PrismaticClaude.McpAutoLoader

  @health_check_interval :timer.seconds(30)
  @restart_delay :timer.seconds(5)
  @max_restarts 5
  @max_seconds 60

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    Logger.info("[McpSupervisor] Starting MCP supervision infrastructure")

    children = [
      # Health monitor process
      {__MODULE__.HealthMonitor, []},

      # MCP server persistence manager
      {__MODULE__.PersistenceManager, []},

      # Service integration wrapper
      {__MODULE__.ServiceIntegration, []}
    ]

    opts = [
      strategy: :one_for_one,
      max_restarts: @max_restarts,
      max_seconds: @max_seconds
    ]

    Supervisor.init(children, opts)
  end

  def health_status do
    with {:ok, connector_status} <- McpConnector.status(),
         {:ok, autoloader_status} <- McpAutoLoader.health_status(),
         {:ok, blackboard_status} <- check_blackboard_health() do
      %{
        status: :healthy,
        components: %{
          connector: connector_status,
          autoloader: autoloader_status,
          blackboard: blackboard_status
        },
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    else
      error ->
        Logger.warning("[McpSupervisor] Health check failed: #{inspect(error)}")

        %{
          status: :unhealthy,
          error: error,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }
    end
  end

  def restart_mcp_services do
    Logger.info("[McpSupervisor] Manual restart requested")

    with :ok <- restart_component(:autoloader),
         :ok <- restart_component(:connector),
         :ok <- restart_component(:persistence) do
      Logger.info("[McpSupervisor] All components restarted successfully")
      :ok
    else
      error ->
        Logger.error("[McpSupervisor] Failed to restart components: #{inspect(error)}")
        {:error, :restart_failed}
    end
  end

  def get_service_status do
    case health_status() do
      %{status: :healthy} = status ->
        Map.put(status, :service_ready, true)

      %{status: :unhealthy} = status ->
        Map.put(status, :service_ready, false)
    end
  end

  defp check_blackboard_health do
    try do
      stats = Blackboard.stats()

      case stats do
        %{total_entries: _} ->
          {:ok, :healthy}

        _ ->
          {:error, :blackboard_unavailable}
      end
    rescue
      error ->
        {:error, {:blackboard_error, error}}
    end
  end

  defp restart_component(component) do
    case component do
      :autoloader ->
        # Restart auto-loader
        case McpAutoLoader.load_all() do
          {:ok, _} -> :ok
          error -> error
        end

      :connector ->
        # Restart connector (handled by its supervisor)
        :ok

      :persistence ->
        # Restart persistence manager
        case __MODULE__.PersistenceManager.restart() do
          :ok -> :ok
          error -> error
        end
    end
  end

  # Health Monitor Process
  defmodule HealthMonitor do
    @moduledoc """
    Continuous health monitoring for MCP infrastructure.
    """

    use GenServer
    require Logger

    def start_link(_) do
      GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
    end

    @impl true
    def init(state) do
      Logger.info("[McpSupervisor.HealthMonitor] Starting health monitoring")

      # Schedule first health check
      schedule_health_check()

      {:ok, Map.put(state, :last_health_check, DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second))}
    end

    @impl true
    def handle_info(:health_check, state) do
      Logger.debug("[McpSupervisor.HealthMonitor] Performing health check")

      health = Prismatic.McpSupervisor.health_status()

      case health.status do
        :healthy ->
          Logger.debug("[McpSupervisor.HealthMonitor] All systems healthy")

        :unhealthy ->
          Logger.warning(
            "[McpSupervisor.HealthMonitor] Unhealthy system detected: #{inspect(health.error)}"
          )

          # Attempt automatic recovery (fire-and-forget async task)
          Task.start(fn ->
            # credo:disable-for-next-line Prismatic.Credo.Check.ProcessSleepInLib
            Process.sleep(@restart_delay)  # Safe: fire-and-forget async recovery task
            Prismatic.McpSupervisor.restart_mcp_services()
          end)
      end

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :mcp_supervisor, :health_check],
        %{status: if(health.status == :healthy, do: 1, else: 0)},
        %{health: health}
      )

      # Store health data in Blackboard for monitoring
      store_health_metrics(health)

      # Schedule next check
      schedule_health_check()

      {:noreply, Map.put(state, :last_health_check, DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second))}
    end

    defp schedule_health_check do
      Process.send_after(self(), :health_check, @health_check_interval)
    end

    defp store_health_metrics(health) do
      try do
        timestamp = DateTime.to_unix(health.timestamp)

        Blackboard.put("health_metrics", "mcp_health_#{timestamp}", health,
          ttl: 3600,
          metadata: %{"component" => "mcp_supervisor", "type" => "health_check"}
        )
      rescue
        error ->
          Logger.warning("[HealthMonitor] Failed to store metrics: #{inspect(error)}")
      end
    end
  end

  # Persistence Manager
  defmodule PersistenceManager do
    @moduledoc """
    Manages MCP server state persistence and recovery.
    """

    use GenServer
    require Logger

    @persistence_file "priv/mcp_state.dat"

    def start_link(_) do
      GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
    end

    def restart do
      GenServer.call(__MODULE__, :restart)
    end

    def save_state(state) do
      GenServer.cast(__MODULE__, {:save_state, state})
    end

    def load_state do
      GenServer.call(__MODULE__, :load_state)
    end

    @impl true
    def init(_) do
      Logger.info("[McpSupervisor.PersistenceManager] Starting persistence manager")

      # Load previous state if available
      state = load_previous_state()

      # Save current state periodically
      schedule_state_save()

      {:ok, state}
    end

    @impl true
    def handle_call(:restart, _from, state) do
      Logger.info("[PersistenceManager] Restarting persistence manager")

      # Clear any corrupted state
      new_state = %{}

      # Reload from file
      loaded_state = load_previous_state()

      {:reply, :ok, Map.merge(new_state, loaded_state)}
    end

    @impl true
    def handle_call(:load_state, _from, state) do
      {:reply, state, state}
    end

    @impl true
    def handle_cast({:save_state, new_state}, _state) do
      save_to_file(new_state)
      {:noreply, new_state}
    end

    @impl true
    def handle_info(:save_state, state) do
      # Get current MCP state
      current_state = collect_current_state()

      # Save to file
      save_to_file(current_state)

      # Schedule next save
      schedule_state_save()

      {:noreply, Map.merge(state, current_state)}
    end

    defp load_previous_state do
      case File.read(@persistence_file) do
        {:ok, data} ->
          case :erlang.binary_to_term(data) do
            state when is_map(state) ->
              Logger.info("[PersistenceManager] Loaded previous state")
              state

            _ ->
              Logger.warning("[PersistenceManager] Invalid state file format")
              %{}
          end

        {:error, :enoent} ->
          Logger.info("[PersistenceManager] No previous state file found")
          %{}

        {:error, reason} ->
          Logger.error("[PersistenceManager] Failed to read state file: #{inspect(reason)}")
          %{}
      end
    end

    defp save_to_file(state) do
      # Ensure directory exists
      File.mkdir_p!(Path.dirname(@persistence_file))

      data = :erlang.term_to_binary(state)

      case File.write(@persistence_file, data) do
        :ok ->
          Logger.debug("[PersistenceManager] State saved successfully")

        {:error, reason} ->
          Logger.error("[PersistenceManager] Failed to save state: #{inspect(reason)}")
      end
    end

    defp collect_current_state do
      %{
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        mcp_health: Prismatic.McpSupervisor.health_status(),
        autoloader_status: McpAutoLoader.health_status() |> elem(1)
      }
    end

    defp schedule_state_save do
      Process.send_after(self(), :save_state, :timer.minutes(5))
    end
  end

  # Service Integration
  defmodule ServiceIntegration do
    @moduledoc """
    Integration with systemd/launchd services for seamless service management.
    """

    use GenServer
    require Logger

    def start_link(_) do
      GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
    end

    @impl true
    def init(state) do
      Logger.info("[McpSupervisor.ServiceIntegration] Starting service integration")

      # Register with service manager
      register_with_service_manager()

      # Setup signal handlers for graceful shutdown
      setup_signal_handlers()

      {:ok, state}
    end

    defp register_with_service_manager do
      # Send readiness signal to systemd/launchd
      case System.get_env("NOTIFY_SOCKET") do
        nil ->
          Logger.debug("[ServiceIntegration] No systemd notification socket")

        socket_path ->
          Logger.info("[ServiceIntegration] Notifying systemd of readiness")
          notify_systemd("READY=1")
      end
    end

    defp setup_signal_handlers do
      # Handle SIGTERM for graceful shutdown
      Process.flag(:trap_exit, true)

      # Handle USR1 for reload
      if function_exported?(System, :signal, 2) do
        System.signal(:sigusr1, fn ->
          Logger.info("[ServiceIntegration] Received USR1 - reloading MCP services")
          Prismatic.McpSupervisor.restart_mcp_services()
        end)
      end
    end

    defp notify_systemd(message) do
      case System.get_env("NOTIFY_SOCKET") do
        nil ->
          :ok

        socket_path ->
          try do
            {:ok, socket} = :gen_udp.open(0, [:local])
            :ok = :gen_udp.send(socket, {:local, socket_path}, 0, message)
            :gen_udp.close(socket)
            Logger.debug("[ServiceIntegration] Sent to systemd: #{message}")
          rescue
            error ->
              Logger.warning("[ServiceIntegration] Failed to notify systemd: #{inspect(error)}")
          end
      end
    end
  end
end
