defmodule Prismatic.Storage.TelemetrySupervisor do
  @moduledoc """
  Sub-supervisor for PrismaticStorage telemetry collection processes.

  This supervisor manages all telemetry-related GenServer processes that collect
  system and storage metrics. It supervises:

  - **SystemCollector**: System-level metrics (CPU, memory, disk I/O)
  - **HealthCollector**: Adapter health checks and availability monitoring
  - **OperationCollector**: Operation-level telemetry (latency, throughput)
  - **RealDataCollector**: Real-time data collection for dashboards
  - **AdapterMonitor**: Continuous adapter monitoring and alerting

  ## Supervision Strategy

  Uses `:one_for_one` strategy - if one collector crashes, only that collector restarts.
  This ensures telemetry failures don't cascade and don't affect storage operations.

  ## Restart Strategies

  All collectors use `:permanent` restart:
  - Always restart on crash
  - Metrics collection should be continuous
  - Acceptable to lose in-flight metrics (counters reset)

  ## Telemetry Events

  Emits supervisor-level telemetry:
  - `[:prismatic, :storage, :telemetry_supervisor, :init]`
  - `[:prismatic, :storage, :telemetry_supervisor, :collector_restarted]`

  ## Performance Impact

  Telemetry collection is designed to have minimal overhead:
  - Collectors run in separate processes (non-blocking)
  - Metrics are aggregated asynchronously
  - No impact on critical storage operations

  ## Examples

      # Start the supervisor (normally started by Storage.Supervisor)
      {:ok, pid} = Prismatic.Storage.TelemetrySupervisor.start_link([])

      # Check supervisor status
      health = Prismatic.Storage.TelemetrySupervisor.health_status()

  """

  use Supervisor

  require Logger

  @doc """
  Starts the Telemetry subsystem supervisor.

  ## Options

  - `:name` - Registered name for the supervisor (default: `__MODULE__`)
  - `:collection_interval` - Metrics collection interval in ms (default: 5000)

  ## Examples

      {:ok, pid} = Prismatic.Storage.TelemetrySupervisor.start_link([])

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(opts) do
    collection_interval = Keyword.get(opts, :collection_interval, 5000)

    Logger.info("Starting Telemetry Supervisor (collection_interval: #{collection_interval}ms)")

    # Emit telemetry for supervisor initialization
    :telemetry.execute(
      [:prismatic, :storage, :telemetry_supervisor, :init],
      %{timestamp: System.system_time()},
      %{supervisor: __MODULE__, collection_interval: collection_interval}
    )

    children = [
      # 1. SystemCollector - CPU, memory, disk metrics
      {PrismaticStorage.Telemetry.SystemCollector, [interval: collection_interval]},

      # 2. HealthCollector - Adapter health checks
      {PrismaticStorage.Telemetry.HealthCollector, [interval: collection_interval]},

      # 3. OperationCollector - Operation-level telemetry
      {PrismaticStorage.Telemetry.OperationCollector, [interval: collection_interval]},

      # 4. RealDataCollector - Real-time dashboard data
      {PrismaticStorage.Telemetry.RealDataCollector, [interval: collection_interval]},

      # 5. AdapterMonitor - Continuous adapter monitoring
      {PrismaticStorage.Telemetry.AdapterMonitor, [interval: collection_interval]}
    ]

    # Use :one_for_one strategy
    # - Independent collector failures don't affect others
    # - Telemetry failures are isolated from storage operations
    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Returns the count of running telemetry collectors.

  ## Examples

      count = Prismatic.Storage.TelemetrySupervisor.collector_count()
      # => 5

  """
  @spec collector_count() :: non_neg_integer()
  def collector_count do
    __MODULE__
    |> Supervisor.which_children()
    |> length()
  end

  @doc """
  Returns health status of all telemetry collectors.

  ## Examples

      health = Prismatic.Storage.TelemetrySupervisor.health_status()
      # => %{
      #   system_collector: :healthy,
      #   health_collector: :healthy,
      #   operation_collector: :healthy,
      #   real_data_collector: :healthy,
      #   adapter_monitor: :healthy,
      #   total_collectors: 5,
      #   running: 5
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
            PrismaticStorage.Telemetry.SystemCollector -> :system_collector
            PrismaticStorage.Telemetry.HealthCollector -> :health_collector
            PrismaticStorage.Telemetry.OperationCollector -> :operation_collector
            PrismaticStorage.Telemetry.RealDataCollector -> :real_data_collector
            PrismaticStorage.Telemetry.AdapterMonitor -> :adapter_monitor
            _ -> id
          end

        Map.put(acc, child_name, status)
      end)

    running_count =
      children
      |> Enum.count(fn {_id, pid, _type, _modules} ->
        is_pid(pid) and Process.alive?(pid)
      end)

    Map.merge(health_map, %{
      total_collectors: length(children),
      running: running_count
    })
  end

  @doc """
  Pauses all telemetry collection (for maintenance or testing).

  ## Examples

      :ok = Prismatic.Storage.TelemetrySupervisor.pause_collection()

  """
  @spec pause_collection() :: :ok
  def pause_collection do
    Logger.info("Pausing telemetry collection")

    children = Supervisor.which_children(__MODULE__)

    Enum.each(children, fn {_id, pid, _type, _modules} ->
      if is_pid(pid) and Process.alive?(pid) do
        # Send pause message to each collector
        # (Assumes collectors implement handle_cast(:pause, state))
        send(pid, :pause_collection)
      end
    end)

    :ok
  end

  @doc """
  Resumes all telemetry collection.

  ## Examples

      :ok = Prismatic.Storage.TelemetrySupervisor.resume_collection()

  """
  @spec resume_collection() :: :ok
  def resume_collection do
    Logger.info("Resuming telemetry collection")

    children = Supervisor.which_children(__MODULE__)

    Enum.each(children, fn {_id, pid, _type, _modules} ->
      if is_pid(pid) and Process.alive?(pid) do
        # Send resume message to each collector
        send(pid, :resume_collection)
      end
    end)

    :ok
  end

  @doc """
  Returns detailed metrics from all collectors.

  ## Examples

      metrics = Prismatic.Storage.TelemetrySupervisor.collect_all_metrics()
      # => %{
      #   system: %{cpu: 45.2, memory: 62.5, ...},
      #   health: %{adapters_healthy: 4, adapters_total: 5, ...},
      #   operations: %{total: 1250, avg_latency_ms: 12.5, ...},
      #   ...
      # }

  """
  @spec collect_all_metrics() :: map()
  def collect_all_metrics do
    children = Supervisor.which_children(__MODULE__)

    Enum.reduce(children, %{}, fn {id, pid, _type, _modules}, acc ->
      if is_pid(pid) and Process.alive?(pid) do
        # Call each collector's get_metrics/0 function
        metrics =
          try do
            collector_module =
              case id do
                PrismaticStorage.Telemetry.SystemCollector -> :system
                PrismaticStorage.Telemetry.HealthCollector -> :health
                PrismaticStorage.Telemetry.OperationCollector -> :operations
                PrismaticStorage.Telemetry.RealDataCollector -> :real_data
                PrismaticStorage.Telemetry.AdapterMonitor -> :adapter_monitor
                _ -> id
              end

            # TODO(PLAT-1221): Implement actual metrics collection via GenServer.call [priority:high, analytics]
            {collector_module, %{status: :collecting}}
          rescue
            _error ->
              {id, %{status: :error}}
          end

        Map.put(acc, elem(metrics, 0), elem(metrics, 1))
      else
        acc
      end
    end)
  end
end
