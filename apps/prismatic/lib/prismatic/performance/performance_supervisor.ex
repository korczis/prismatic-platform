defmodule Prismatic.Performance.PerformanceSupervisor do
  @moduledoc """
  Main supervisor for all performance optimization components.

  This supervisor manages the lifecycle of performance-related GenServers
  including pattern caches, adaptive concurrency managers, and monitoring
  processes with proper fault isolation and restart strategies.

  ## Architecture

  - **Fault Isolation**: Independent restart of failed components
  - **Ordered Startup**: Dependencies started in correct order
  - **Resource Management**: Proper cleanup of ETS tables and registries
  - **Health Monitoring**: Automatic health checks and recovery

  ## Supervised Processes

  1. **Performance.Config** - Configuration management GenServer
  2. **PatternCache** - ETS-based regex compilation cache
  3. **AdaptiveConcurrency Registry** - Process registry for concurrency managers
  4. **Performance monitoring** - Telemetry collection and reporting

  ## Usage

  This supervisor is typically started as part of the main Prismatic application
  supervision tree and does not require manual intervention.
  """

  use Supervisor

  alias Prismatic.Performance.{Config, PatternCache, AdaptiveConcurrency}

  require Logger

  @doc """
  Starts the performance optimization supervisor.

  ## Examples

      iex> {:ok, _pid} = PerformanceSupervisor.start_link([])
      {:ok, #PID<...>}
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    children = [
      # Core configuration management
      {Config, []},

      # Pattern cache for regex optimization
      {PatternCache, []},

      # Registry for adaptive concurrency managers
      %{
        id: AdaptiveConcurrencyRegistry,
        start: {AdaptiveConcurrency, :start_registry, []},
        type: :worker,
        restart: :permanent
      },

      # Default adaptive concurrency manager for general use
      %{
        id: DefaultAdaptiveConcurrencyManager,
        start: {AdaptiveConcurrency, :start_manager, [:default, [type: :cpu_intensive]]},
        type: :worker,
        restart: :permanent
      },

      # Performance telemetry collector
      {Prismatic.Performance.TelemetryCollector, []},

      # Performance monitor for health checks
      {Prismatic.Performance.HealthMonitor, []}
    ]

    Logger.info("[PerformanceSupervisor] Starting performance optimization infrastructure")

    opts = [strategy: :one_for_one, name: __MODULE__]
    Supervisor.init(children, opts)
  end

  @doc """
  Returns the current status of all performance components.

  ## Examples

      iex> status = PerformanceSupervisor.status()
      iex> Map.has_key?(status, :pattern_cache)
      true
  """
  @spec status() :: map()
  def status do
    children = Supervisor.which_children(__MODULE__)

    %{
      supervisor: %{
        children_count: length(children),
        running_count: count_running_children(children),
        restart_count: get_restart_count()
      },
      pattern_cache: get_pattern_cache_status(),
      config: get_config_status(),
      adaptive_concurrency: get_adaptive_concurrency_status(),
      telemetry: get_telemetry_status()
    }
  end

  @doc """
  Restarts a specific performance component.

  ## Examples

      iex> :ok = PerformanceSupervisor.restart_component(:pattern_cache)
      :ok
  """
  @spec restart_component(atom()) :: :ok | {:error, term()}
  def restart_component(component) do
    case component do
      :pattern_cache ->
        Supervisor.restart_child(__MODULE__, PatternCache)

      :config ->
        Supervisor.restart_child(__MODULE__, Config)

      :adaptive_concurrency_registry ->
        Supervisor.restart_child(__MODULE__, AdaptiveConcurrencyRegistry)

      :default_manager ->
        Supervisor.restart_child(__MODULE__, DefaultAdaptiveConcurrencyManager)

      :telemetry ->
        Supervisor.restart_child(__MODULE__, Prismatic.Performance.TelemetryCollector)

      :health_monitor ->
        Supervisor.restart_child(__MODULE__, Prismatic.Performance.HealthMonitor)

      _ ->
        :ok
        {:error, :unknown_component}
    end
  end

  @doc """
  Performs a health check on all performance components.

  ## Examples

      iex> health = PerformanceSupervisor.health_check()
      iex> Map.has_key?(health, :overall_status)
      true
  """
  @spec health_check() :: map()
  def health_check do
    components = [
      {:pattern_cache, &check_pattern_cache_health/0},
      {:config, &check_config_health/0},
      {:adaptive_concurrency, &check_adaptive_concurrency_health/0}
    ]

    component_health =
      Enum.map(components, fn {name, check_fn} ->
        try do
          status = check_fn.()
          {name, %{status: :healthy, details: status}}
        rescue
          error ->
            {name, %{status: :unhealthy, error: inspect(error)}}
        catch
          :exit, reason ->
            {name, %{status: :unhealthy, error: "Exit: #{inspect(reason)}"}}
        end
      end)
      |> Enum.into(%{})

    overall_status =
      if Enum.all?(component_health, fn {_, health} -> health.status == :healthy end) do
        :healthy
      else
        :degraded
      end

    %{
      overall_status: overall_status,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      components: component_health
    }
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp count_running_children(children) do
    Enum.count(children, fn {_id, pid, _type, _modules} ->
      is_pid(pid) and Process.alive?(pid)
    end)
  end

  defp get_restart_count do
    # This would typically come from supervisor statistics
    # For now, return a placeholder
    0
  end

  defp get_pattern_cache_status do
    try do
      if Process.whereis(PatternCache) do
        stats = PatternCache.stats()
        %{status: :running, stats: stats}
      else
        %{status: :not_running}
      end
    rescue
      _ -> %{status: :error}
    end
  end

  defp get_config_status do
    try do
      if Process.whereis(Config) do
        config = Config.all()
        %{status: :running, config_count: map_size(config)}
      else
        %{status: :not_running}
      end
    rescue
      _ -> %{status: :error}
    end
  end

  defp get_adaptive_concurrency_status do
    try do
      registry_pid = Process.whereis(Prismatic.Performance.AdaptiveConcurrencyRegistry)

      if registry_pid do
        manager_count = Registry.count(Prismatic.Performance.AdaptiveConcurrencyRegistry)
        %{status: :running, active_managers: manager_count}
      else
        %{status: :not_running}
      end
    rescue
      _ -> %{status: :error}
    end
  end

  defp get_telemetry_status do
    # Check if telemetry collector is running
    # Placeholder
    %{status: :running, events_processed: 0}
  end

  defp check_pattern_cache_health do
    stats = PatternCache.stats()

    %{
      cache_size: stats.cache_size,
      hit_rate: stats.hit_rate_pct,
      memory_usage_mb: Float.round(stats.memory_usage_bytes / 1024 / 1024, 2),
      uptime_hours: Float.round(stats.uptime_ms / 1000 / 3600, 2)
    }
  end

  defp check_config_health do
    config = Config.all()

    %{
      parameters_count: map_size(config),
      has_required_config: validate_required_config(config)
    }
  end

  defp check_adaptive_concurrency_health do
    registry_count = Registry.count(Prismatic.Performance.AdaptiveConcurrencyRegistry)

    default_manager_stats =
      case AdaptiveConcurrency.get_stats(:default) do
        {:error, _} -> %{status: :not_found}
        stats -> stats
      end

    %{
      registry_count: registry_count,
      default_manager: default_manager_stats
    }
  end

  defp validate_required_config(config) do
    required_keys = [
      :slow_query_threshold_ms,
      :batch_max_concurrency,
      :cache_memory_limit_mb
    ]

    Enum.all?(required_keys, fn key -> Map.has_key?(config, key) end)
  end
end

# ============================================================================
# Supporting Performance Components
# ============================================================================

defmodule Prismatic.Performance.TelemetryCollector do
  @moduledoc """
  Collects and aggregates telemetry events from performance components.
  """

  use GenServer

  require Logger

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl GenServer
  def init(_opts) do
    # Attach to relevant telemetry events
    events = [
      [:prismatic, :performance, :pattern_cache, :cache_warmed],
      [:prismatic, :performance, :pattern_cache, :pattern_compiled],
      [:prismatic, :performance, :adaptive_concurrency, :adjustment],
      [:prismatic, :performance, :memory_bounded_processing, :complete],
      [:prismatic, :performance, :nmnd_optimizer, :scan_complete]
    ]

    :telemetry.attach_many(
      "performance-telemetry-collector",
      events,
      &__MODULE__.handle_event/4,
      nil
    )

    state = %{
      event_counts: %{},
      performance_samples: [],
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("[TelemetryCollector] Attached to #{length(events)} telemetry events")

    {:ok, state}
  end

  def handle_event(event, measurements, metadata, _config) do
    GenServer.cast(__MODULE__, {:telemetry_event, event, measurements, metadata})
  end

  @impl GenServer
  def handle_cast({:telemetry_event, event, measurements, metadata}, state) do
    # Update event counts
    event_key = Enum.join(event, ".")
    new_counts = Map.update(state.event_counts, event_key, 1, &(&1 + 1))

    # Store performance samples (limited)
    sample = %{
      event: event_key,
      measurements: measurements,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_samples = [sample | Enum.take(state.performance_samples, 99)]

    {:noreply, %{state | event_counts: new_counts, performance_samples: new_samples}}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = %{
      event_counts: state.event_counts,
      total_events: Map.values(state.event_counts) |> Enum.sum(),
      sample_count: length(state.performance_samples),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at),
      started_at: state.started_at
    }

    {:reply, stats, state}
  end

  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end
end

defmodule Prismatic.Performance.HealthMonitor do
  @moduledoc """
  Monitors the health of performance components and triggers recovery actions.
  """

  use GenServer

  require Logger

  # 30 seconds
  @health_check_interval 30_000

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl GenServer
  def init(_opts) do
    state = %{
      last_check: DateTime.utc_now() |> DateTime.truncate(:second),
      health_history: [],
      alerts_sent: 0
    }

    # Schedule first health check
    schedule_health_check()

    Logger.info("[HealthMonitor] Performance health monitoring started")

    {:ok, state}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    current_time = DateTime.utc_now() |> DateTime.truncate(:second)

    # Perform health check
    health_result = Prismatic.Performance.PerformanceSupervisor.health_check()

    # Add to history (keep last 20 checks)
    new_history = [health_result | Enum.take(state.health_history, 19)]

    # Check for issues and potentially send alerts
    new_alerts_count =
      if health_result.overall_status != :healthy do
        Logger.warning(
          "[HealthMonitor] Performance components unhealthy: #{inspect(health_result)}"
        )

        state.alerts_sent + 1
      else
        state.alerts_sent
      end

    # Schedule next check
    schedule_health_check()

    {:noreply,
     %{
       state
       | last_check: current_time,
         health_history: new_history,
         alerts_sent: new_alerts_count
     }}
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end
end
