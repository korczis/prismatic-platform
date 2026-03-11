defmodule Prismatic.Storage.Supervisor do
  @moduledoc """
  Supervisor for PrismaticStorage subsystem processes.

  This supervisor manages all storage-related GenServer processes with proper
  fault tolerance and restart strategies. It supervises:

  - **DashboardCache**: High-performance ETS-based caching for dashboard data
  - **Analytics**: Storage analytics and metrics aggregation
  - **MetricsCollector**: Real-time metrics collection
  - **TelemetrySupervisor**: Sub-supervisor for telemetry processes

  **Note**: Registry is managed by PrismaticStorage.Application, not this supervisor.

  ## Supervision Strategy

  Uses `:one_for_one` strategy with **ordered startup**:
  1. DashboardCache starts first (required by dashboard)
  2. Analytics, MetricsCollector can start in parallel
  3. TelemetrySupervisor starts last

  ## Restart Strategies

  - **DashboardCache**: `:permanent` - Always restart (dashboard data critical)
  - **Analytics**: `:permanent` - Always restart (business intelligence)
  - **MetricsCollector**: `:permanent` - Always restart (monitoring)
  - **TelemetrySupervisor**: `:permanent` - Always restart (contains telemetry processes)

  ## State Recovery

  - **DashboardCache**: ETS table recreated on restart (cache warmup required)
  - **Analytics**: Reloads historical metrics from Blackboard
  - **MetricsCollector**: Current metrics are ephemeral (acceptable loss)

  ## Critical Dependency

  **CRITICAL**: Registry (managed by PrismaticStorage.Application) MUST be available
  before any storage operations. This supervisor assumes Registry is already running.

  ## Telemetry Events

  Emits supervisor-level telemetry:
  - `[:prismatic, :storage, :supervisor, :init]`

  ## Examples

      # Start the supervisor (normally started by main application)
      {:ok, pid} = Prismatic.Storage.Supervisor.start_link([])

      # Check supervisor status
      children = Supervisor.which_children(Prismatic.Storage.Supervisor)

      # Get health status
      health = Prismatic.Storage.Supervisor.health_status()

  """

  use Supervisor

  require Logger

  @doc """
  Starts the Storage subsystem supervisor.

  ## Options

  - `:name` - Registered name for the supervisor (default: `__MODULE__`)

  ## Examples

      {:ok, pid} = Prismatic.Storage.Supervisor.start_link([])

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(_opts) do
    Logger.info("Starting Storage Supervisor with fault-tolerant supervision")

    # Install circuit breakers for external services
    install_circuit_breakers()

    # Emit telemetry for supervisor initialization
    :telemetry.execute(
      [:prismatic, :storage, :supervisor, :init],
      %{timestamp: System.system_time()},
      %{supervisor: __MODULE__}
    )

    children = [
      # Note: Registry is managed by PrismaticStorage.Application

      # 1. DashboardCache - High-performance ETS-based caching for dashboard data
      %{
        id: Prismatic.Adapters.DashboardCache,
        start: {Prismatic.Adapters.DashboardCache, :start_link, [[]]},
        restart: :permanent,
        shutdown: 5000,
        type: :worker
      },

      # 2. Analytics - Business intelligence metrics
      %{
        id: PrismaticStorage.Analytics,
        start: {PrismaticStorage.Analytics, :start_link, [[]]},
        restart: :permanent,
        shutdown: 5000,
        type: :worker
      },

      # 3. MetricsCollector - Real-time metrics
      %{
        id: PrismaticStorage.MetricsCollector,
        start: {PrismaticStorage.MetricsCollector, :start_link, [[]]},
        restart: :permanent,
        shutdown: 5000,
        type: :worker
      },

      # 4. TelemetrySupervisor - Sub-supervisor for telemetry processes
      {Prismatic.Storage.TelemetrySupervisor, []}
    ]

    # Use :one_for_one strategy
    # - If Analytics crashes, only Analytics restarts
    # - Independent failure isolation
    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Returns the count of running children supervised by this supervisor.

  ## Examples

      count = Prismatic.Storage.Supervisor.child_count()
      # => 3

  """
  @spec child_count() :: non_neg_integer()
  def child_count do
    __MODULE__
    |> Supervisor.which_children()
    |> length()
  end

  @doc """
  Returns health status of all supervised children.

  ## Examples

      health = Prismatic.Storage.Supervisor.health_status()
      # => %{
      #   analytics: :healthy,
      #   metrics_collector: :healthy,
      #   telemetry_supervisor: :healthy,
      #   total_children: 3,
      #   running: 3
      # }

  """
  @spec health_status() :: map()
  def health_status do
    children = Supervisor.which_children(__MODULE__)

    health_map =
      children
      |> Enum.reduce(%{}, fn {id, pid, _type, _modules}, acc ->
        status =
          cond do
            is_pid(pid) and Process.alive?(pid) -> :healthy
            pid == :restarting -> :restarting
            pid == :undefined -> :not_started
            true -> :unhealthy
          end

        child_name =
          case id do
            Prismatic.Adapters.DashboardCache -> :dashboard_cache
            PrismaticStorage.Analytics -> :analytics
            PrismaticStorage.MetricsCollector -> :metrics_collector
            Prismatic.Storage.TelemetrySupervisor -> :telemetry_supervisor
            _ -> id
          end

        Map.put(acc, child_name, status)
      end)

    running_count =
      children
      |> Enum.count(fn {_id, pid, _type, _modules} ->
        is_pid(pid) and Process.alive?(pid)
      end)

    overall_status =
      if running_count == length(children) do
        :healthy
      else
        :degraded
      end

    Map.merge(health_map, %{
      total_children: length(children),
      running: running_count,
      overall_status: overall_status
    })
  end

  @doc """
  Returns detailed information about supervised children.

  ## Examples

      info = Prismatic.Storage.Supervisor.children_info()
      # => [
      #   %{id: PrismaticStorage.Analytics, pid: #PID<0.123.0>, status: :running, ...},
      #   ...
      # ]

  """
  @spec children_info() :: [map()]
  def children_info do
    __MODULE__
    |> Supervisor.which_children()
    |> Enum.map(fn {id, pid, type, modules} ->
      %{
        id: id,
        pid: pid,
        type: type,
        modules: modules,
        status:
          cond do
            is_pid(pid) and Process.alive?(pid) -> :running
            pid == :restarting -> :restarting
            pid == :undefined -> :not_started
            true -> :stopped
          end
      }
    end)
  end

  # Private Functions

  # Install circuit breakers for all external services
  defp install_circuit_breakers do
    Logger.info("Installing circuit breakers for external services")

    # Meilisearch circuit breaker (full-text search)
    PrismaticStorage.CircuitBreaker.install(:meilisearch,
      failure_threshold: 5,
      failure_window: 60_000,
      reset_timeout: 30_000
    )

    # KuzuDB circuit breaker (graph database) - CONDITIONAL
    # Only install if KuzuDB is enabled via KUZU_ENABLED environment variable
    if System.get_env("KUZU_ENABLED") == "true" do
      PrismaticStorage.CircuitBreaker.install(:kuzudb,
        failure_threshold: 5,
        failure_window: 60_000,
        reset_timeout: 30_000
      )

      Logger.info("KuzuDB circuit breaker installed (KUZU_ENABLED=true)")
    else
      Logger.info("KuzuDB circuit breaker skipped (KUZU_ENABLED not set)")
    end

    # External API circuit breaker (property data, OSINT sources)
    PrismaticStorage.CircuitBreaker.install(:external_api,
      failure_threshold: 3,
      failure_window: 30_000,
      reset_timeout: 60_000
    )

    Logger.info("Circuit breakers installed successfully")
  end
end
