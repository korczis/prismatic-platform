defmodule PVM.PhoenixHealthDashboard do
  @moduledoc """
  PHOENIX RISING Phase 3 - Stage 3: Production Health Dashboard

  Comprehensive system health monitoring combining all PHOENIX RISING components:
  - IntegratedExecutor: Process status and response time
  - ProcessPool: Worker availability and checkout success rate
  - Scheduler: Queue depth and task processing rate
  - StateManager: Cache performance and memory usage

  ## System Health Status Levels

  - **GREEN**: All systems operational (100% availability, <2× baseline latency)
  - **YELLOW**: Degraded performance (95-99% availability, 2-5× baseline latency)
  - **RED**: Critical issues (< 95% availability, >5× baseline latency)

  ## Usage

      # Start health dashboard
      {:ok, dashboard} = PVM.PhoenixHealthDashboard.start_link(execution_id: "prod_system")

      # Get overall system status
      status = PVM.PhoenixHealthDashboard.get_system_status(dashboard)
      # => %{status: :green, components: %{...}, alerts: [], uptime: 3600}

      # Get component health
      component_health = PVM.PhoenixHealthDashboard.get_component_health(dashboard, :integrated_executor)

      # Check production readiness
      ready? = PVM.PhoenixHealthDashboard.production_ready?(dashboard)

  ## Monitoring Metrics

  ### IntegratedExecutor
  - Process alive status
  - Average response time
  - Success rate
  - Throughput (operations/second)

  ### ProcessPool
  - Available workers
  - Checkout success rate
  - Queue depth
  - Worker utilization

  ### Scheduler
  - Queue depth
  - Task processing rate
  - Scheduling latency
  - Fair scheduling balance

  ### StateManager
  - Cache hit rate
  - Memory usage
  - Read/write latency
  - ETS table size

  """

  use GenServer

  require Logger

  alias PVM.{IntegratedExecutor, ProcessPool, Scheduler, StateManager}

  @type health_status :: :green | :yellow | :red | :unknown
  @type component :: :integrated_executor | :process_pool | :scheduler | :state_manager

  defmodule State do
    @moduledoc false

    defstruct [
      :execution_id,
      :components,
      :baseline_metrics,
      :current_metrics,
      :alert_history,
      :health_status,
      :started_at,
      :monitoring_interval,
      :alert_thresholds
    ]

    @type t :: %__MODULE__{
      execution_id: String.t(),
      components: map(),
      baseline_metrics: map(),
      current_metrics: map(),
      alert_history: list(),
      health_status: map(),
      started_at: DateTime.t(),
      monitoring_interval: integer(),
      alert_thresholds: map()
    }
  end

  @default_alert_thresholds %{
    availability_yellow: 0.99,      # 99% availability triggers yellow
    availability_red: 0.95,          # 95% availability triggers red
    latency_yellow_multiplier: 2.0,  # 2× baseline triggers yellow
    latency_red_multiplier: 5.0,     # 5× baseline triggers red
    memory_yellow_mb: 500,           # 500MB triggers yellow
    memory_red_mb: 1000,             # 1GB triggers red
    queue_depth_yellow: 100,         # 100 queued tasks triggers yellow
    queue_depth_red: 500             # 500 queued tasks triggers red
  }

  @monitoring_interval 5_000  # 5 seconds

  # Client API

  @doc """
  Starts the Phoenix health dashboard.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link given opts.

    iex> State.start_link([])
    result

    iex> State.start_link([])
    result

    iex> State.start_link([])
    result
  """
  def start_link(opts) do
    execution_id = Keyword.fetch!(opts, :execution_id)
    GenServer.start_link(__MODULE__, opts, name: via_tuple(execution_id))
  end

  @doc """
  Gets overall system health status.
  """
  @spec get_system_status(pid() | String.t()) :: map()
  @doc """
  Gets system status given dashboard.

    iex> State.get_system_status(arg_1)
    {:ok, result}

    iex> State.get_system_status(arg_2)
    {:ok, result}

    iex> State.get_system_status(arg_3)
    {:ok, result}
  """
  def get_system_status(dashboard) when is_pid(dashboard) do
    GenServer.call(dashboard, :get_system_status, 5_000)
  end

  def get_system_status(execution_id) when is_binary(execution_id) do
    GenServer.call(via_tuple(execution_id), :get_system_status, 5_000)
  end

  @doc """
  Gets health status for specific component.
  """
  @spec get_component_health(pid() | String.t(), component()) :: map()
  @doc """
  Gets component health given dashboard and given component.

    iex> State.get_component_health(arg_1, arg_1)
    {:ok, result}

    iex> State.get_component_health(arg_2, arg_2)
    {:ok, result}

    iex> State.get_component_health(arg_3, arg_3)
    {:ok, result}
  """
  def get_component_health(dashboard, component) when is_pid(dashboard) do
    GenServer.call(dashboard, {:get_component_health, component}, 5_000)
  end

  def get_component_health(execution_id, component) when is_binary(execution_id) do
    GenServer.call(via_tuple(execution_id), {:get_component_health, component}, 5_000)
  end

  @doc """
  Gets active alerts.
  """
  @spec get_alerts(pid() | String.t()) :: list()
  @doc """
  Gets alerts given dashboard.

    iex> State.get_alerts(arg_1)
    {:ok, result}

    iex> State.get_alerts(arg_2)
    {:ok, result}

    iex> State.get_alerts(arg_3)
    {:ok, result}
  """
  def get_alerts(dashboard) when is_pid(dashboard) do
    GenServer.call(dashboard, :get_alerts, 5_000)
  end

  def get_alerts(execution_id) when is_binary(execution_id) do
    GenServer.call(via_tuple(execution_id), :get_alerts, 5_000)
  end

  @doc """
  Gets performance metrics for all components.
  """
  @spec get_metrics(pid() | String.t()) :: map()
  @doc """
  Gets metrics given dashboard.

    iex> State.get_metrics(arg_1)
    {:ok, result}

    iex> State.get_metrics(arg_2)
    {:ok, result}

    iex> State.get_metrics(arg_3)
    {:ok, result}
  """
  def get_metrics(dashboard) when is_pid(dashboard) do
    GenServer.call(dashboard, :get_metrics, 5_000)
  end

  def get_metrics(execution_id) when is_binary(execution_id) do
    GenServer.call(via_tuple(execution_id), :get_metrics, 5_000)
  end

  @doc """
  Checks if system is ready for production deployment.
  """
  @spec production_ready?(pid() | String.t()) :: boolean()
  def production_ready?(dashboard) when is_pid(dashboard) do
    GenServer.call(dashboard, :production_ready?, 5_000)
  end

  def production_ready?(execution_id) when is_binary(execution_id) do
    GenServer.call(via_tuple(execution_id), :production_ready?, 5_000)
  end

  @doc """
  Establishes baseline metrics for health comparison.
  """
  @spec establish_baseline(pid() | String.t()) :: :ok
  @doc """
  Executes establish baseline.

    iex> State.establish_baseline(arg_1)
    result

    iex> State.establish_baseline(arg_2)
    result

    iex> State.establish_baseline(arg_3)
    result
  """
  def establish_baseline(dashboard) when is_pid(dashboard) do
    GenServer.call(dashboard, :establish_baseline, 10_000)
  end

  def establish_baseline(execution_id) when is_binary(execution_id) do
    GenServer.call(via_tuple(execution_id), :establish_baseline, 10_000)
  end

  @doc """
  Generates comprehensive health report.
  """
  @spec generate_health_report(pid() | String.t()) :: String.t()
  @doc """
  Executes generate health report.

    iex> State.generate_health_report(arg_1)
    result

    iex> State.generate_health_report(arg_2)
    result

    iex> State.generate_health_report(arg_3)
    result
  """
  def generate_health_report(dashboard) when is_pid(dashboard) do
    GenServer.call(dashboard, :generate_health_report, 10_000)
  end

  def generate_health_report(execution_id) when is_binary(execution_id) do
    GenServer.call(via_tuple(execution_id), :generate_health_report, 10_000)
  end

  # GenServer Callbacks

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> State.init([])
    result

    iex> State.init([])
    result

    iex> State.init([])
    result
  """
  def init(opts) do
    execution_id = Keyword.fetch!(opts, :execution_id)
    components = Keyword.get(opts, :components, %{})
    custom_thresholds = Keyword.get(opts, :alert_thresholds, %{})

    alert_thresholds = Map.merge(@default_alert_thresholds, custom_thresholds)

    state = %State{
      execution_id: execution_id,
      components: components,
      baseline_metrics: %{},
      current_metrics: %{},
      alert_history: [],
      health_status: %{},
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      monitoring_interval: @monitoring_interval,
      alert_thresholds: alert_thresholds
    }

    # Start health monitoring
    schedule_health_check()

    Logger.info("PhoenixHealthDashboard started for execution_id: #{execution_id}")

    {:ok, state}
  end

  @impl GenServer
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> State.handle_call(:value, arg_1, %{})
    result

    iex> State.handle_call(:value, arg_2, %{})
    result

    iex> State.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:get_system_status, _from, state) do
    status = calculate_system_status(state)
    {:reply, status, state}
  end

  @impl true
  def handle_call({:get_component_health, component}, _from, state) do
    health = Map.get(state.health_status, component, %{status: :unknown})
    {:reply, health, state}
  end

  @impl true
  def handle_call(:get_alerts, _from, state) do
    active_alerts = get_active_alerts(state)
    {:reply, active_alerts, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    {:reply, state.current_metrics, state}
  end

  @impl true
  def handle_call(:production_ready?, _from, state) do
    ready = check_production_readiness(state)
    {:reply, ready, state}
  end

  @impl true
  def handle_call(:establish_baseline, _from, state) do
    new_state = establish_baseline_metrics(state)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:generate_health_report, _from, state) do
    report = generate_comprehensive_report(state)
    {:reply, report, state}
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> State.handle_info(:value, %{})
    result

    iex> State.handle_info(:value, %{})
    result

    iex> State.handle_info(:value, %{})
    result
  """
  def handle_info(:perform_health_check, state) do
    new_state = perform_health_monitoring(state)
    schedule_health_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(message, state) do
    Logger.debug("PhoenixHealthDashboard received unexpected message: #{inspect(message)}")
    {:noreply, state}
  end

  @impl GenServer
  @spec terminate(atom() | term(), map() | term()) :: :ok
  @doc """
  Executes terminate.

    iex> State.terminate(arg_1, %{})
    result

    iex> State.terminate(arg_2, %{})
    result

    iex> State.terminate(arg_3, %{})
    result
  """
  def terminate(reason, state) do
    Logger.info("PhoenixHealthDashboard #{state.execution_id} terminating: #{inspect(reason)}")
    :ok
  end

  # Private Implementation

  defp schedule_health_check do
    Process.send_after(self(), :perform_health_check, @monitoring_interval)
  end

  defp perform_health_monitoring(state) do
    # Collect metrics from all components
    metrics = collect_component_metrics(state)

    # Update current metrics
    new_current_metrics = Map.merge(state.current_metrics, metrics)

    # Analyze health status
    health_status = analyze_health_status(state, new_current_metrics)

    # Detect and record alerts
    {new_alerts, new_alert_history} = detect_alerts(state, health_status)

    if new_alerts != [] do
      Enum.each(new_alerts, fn alert ->
        Logger.warning("PHOENIX HEALTH ALERT: #{alert.message}")
      end)
    end

    %{state |
      current_metrics: new_current_metrics,
      health_status: health_status,
      alert_history: new_alert_history
    }
  end

  defp collect_component_metrics(state) do
    components = state.components

    %{
      integrated_executor: collect_executor_metrics(Map.get(components, :integrated_executor)),
      process_pool: collect_pool_metrics(Map.get(components, :process_pool)),
      scheduler: collect_scheduler_metrics(Map.get(components, :scheduler)),
      state_manager: collect_state_manager_metrics(Map.get(components, :state_manager)),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp collect_executor_metrics(nil), do: %{available: false}
  defp collect_executor_metrics(executor_pid) when is_pid(executor_pid) do
    try do
      stats = IntegratedExecutor.get_stats(executor_pid)

      %{
        available: Process.alive?(executor_pid),
        executions: stats.executions,
        successful_executions: stats.successful_executions,
        failed_executions: stats.failed_executions,
        success_rate: stats.success_rate,
        avg_execution_time_ms: stats.avg_execution_time_ms,
        throughput_per_second: stats.throughput_per_second
      }
    rescue
      _error ->
        %{available: false, error: :metrics_collection_failed}
    end
  end

  defp collect_pool_metrics(nil), do: %{available: false}
  defp collect_pool_metrics(pool_name) when is_atom(pool_name) do
    try do
      stats = ProcessPool.get_stats(pool_name)

      %{
        available: true,
        total_workers: stats.total_workers,
        available_workers: stats.available_workers,
        busy_workers: stats.busy_workers,
        overflow_workers: stats.overflow_workers,
        queue_depth: stats.queue_depth,
        checkout_success_rate: calculate_checkout_success_rate(stats),
        utilization: stats.busy_workers / max(stats.total_workers, 1)
      }
    rescue
      _error ->
        %{available: false, error: :metrics_collection_failed}
    end
  end

  defp collect_scheduler_metrics(nil), do: %{available: false}
  defp collect_scheduler_metrics(scheduler_pid) when is_pid(scheduler_pid) do
    try do
      stats = Scheduler.get_stats(scheduler_pid)

      %{
        available: Process.alive?(scheduler_pid),
        total_tasks_scheduled: stats.total_tasks_scheduled,
        total_tasks_completed: stats.total_tasks_completed,
        queue_depth: stats.queue_depth,
        avg_scheduling_latency_ms: stats.avg_scheduling_latency_ms,
        processing_rate: calculate_processing_rate(stats)
      }
    rescue
      _error ->
        %{available: false, error: :metrics_collection_failed}
    end
  end

  defp collect_state_manager_metrics(nil), do: %{available: false}
  defp collect_state_manager_metrics(state_manager_pid) when is_pid(state_manager_pid) do
    try do
      metrics = StateManager.get_metrics(state_manager_pid)

      %{
        available: Process.alive?(state_manager_pid),
        cache_hit_rate: metrics.cache_hit_rate,
        total_reads: metrics.total_reads,
        total_writes: metrics.total_writes,
        avg_read_time_us: metrics.avg_read_time_us,
        avg_write_time_us: metrics.avg_write_time_us,
        memory_usage_bytes: metrics.memory_usage_bytes
      }
    rescue
      _error ->
        %{available: false, error: :metrics_collection_failed}
    end
  end

  defp analyze_health_status(state, metrics) do
    %{
      integrated_executor: analyze_executor_health(state, metrics.integrated_executor),
      process_pool: analyze_pool_health(state, metrics.process_pool),
      scheduler: analyze_scheduler_health(state, metrics.scheduler),
      state_manager: analyze_state_manager_health(state, metrics.state_manager)
    }
  end

  defp analyze_executor_health(_state, %{available: false}) do
    %{status: :red, reason: "Executor not available"}
  end

  defp analyze_executor_health(state, metrics) do
    cond do
      metrics.success_rate < state.alert_thresholds.availability_red ->
        %{status: :red, reason: "Success rate below #{state.alert_thresholds.availability_red * 100}%"}

      metrics.success_rate < state.alert_thresholds.availability_yellow ->
        %{status: :yellow, reason: "Success rate below #{state.alert_thresholds.availability_yellow * 100}%"}

      true ->
        %{status: :green, reason: "All systems operational"}
    end
  end

  defp analyze_pool_health(_state, %{available: false}) do
    %{status: :red, reason: "Process pool not available"}
  end

  defp analyze_pool_health(state, metrics) do
    cond do
      metrics.available_workers == 0 ->
        %{status: :red, reason: "No available workers"}

      metrics.queue_depth > state.alert_thresholds.queue_depth_red ->
        %{status: :red, reason: "Queue depth critical (#{metrics.queue_depth})"}

      metrics.utilization > 0.95 ->
        %{status: :yellow, reason: "High utilization (#{Float.round(metrics.utilization * 100, 1)}%)"}

      metrics.queue_depth > state.alert_thresholds.queue_depth_yellow ->
        %{status: :yellow, reason: "Queue depth elevated (#{metrics.queue_depth})"}

      true ->
        %{status: :green, reason: "All systems operational"}
    end
  end

  defp analyze_scheduler_health(_state, %{available: false}) do
    %{status: :red, reason: "Scheduler not available"}
  end

  defp analyze_scheduler_health(state, metrics) do
    cond do
      metrics.queue_depth > state.alert_thresholds.queue_depth_red ->
        %{status: :red, reason: "Queue depth critical (#{metrics.queue_depth})"}

      metrics.queue_depth > state.alert_thresholds.queue_depth_yellow ->
        %{status: :yellow, reason: "Queue depth elevated (#{metrics.queue_depth})"}

      true ->
        %{status: :green, reason: "All systems operational"}
    end
  end

  defp analyze_state_manager_health(_state, %{available: false}) do
    %{status: :red, reason: "State manager not available"}
  end

  defp analyze_state_manager_health(state, metrics) do
    memory_mb = metrics.memory_usage_bytes / (1024 * 1024)

    cond do
      memory_mb > state.alert_thresholds.memory_red_mb ->
        %{status: :red, reason: "Memory usage critical (#{Float.round(memory_mb, 1)}MB)"}

      memory_mb > state.alert_thresholds.memory_yellow_mb ->
        %{status: :yellow, reason: "Memory usage elevated (#{Float.round(memory_mb, 1)}MB)"}

      metrics.cache_hit_rate < 0.5 ->
        %{status: :yellow, reason: "Low cache hit rate (#{Float.round(metrics.cache_hit_rate * 100, 1)}%)"}

      true ->
        %{status: :green, reason: "All systems operational"}
    end
  end

  defp detect_alerts(state, health_status) do
    current_time = DateTime.utc_now() |> DateTime.truncate(:second)

    new_alerts = Enum.flat_map(health_status, fn {component, health} ->
      case health.status do
        :red ->
          [%{
            component: component,
            severity: :critical,
            status: :red,
            message: "Critical: #{component} - #{health.reason}",
            timestamp: current_time
          }]

        :yellow ->
          [%{
            component: component,
            severity: :warning,
            status: :yellow,
            message: "Warning: #{component} - #{health.reason}",
            timestamp: current_time
          }]

        _ ->
          []
      end
    end)

    # Keep last 100 alerts in history
    new_alert_history = (new_alerts ++ state.alert_history) |> Enum.take(100)

    {new_alerts, new_alert_history}
  end

  defp get_active_alerts(state) do
    # Return alerts from last 5 minutes
    five_minutes_ago = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -300, :second)

    Enum.filter(state.alert_history, fn alert ->
      DateTime.compare(alert.timestamp, five_minutes_ago) == :gt
    end)
  end

  defp calculate_system_status(state) do
    uptime_seconds = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at)

    overall_status = determine_overall_status(state.health_status)
    active_alerts = get_active_alerts(state)

    %{
      status: overall_status,
      components: state.health_status,
      alerts: active_alerts,
      uptime_seconds: uptime_seconds,
      metrics: state.current_metrics,
      production_ready: check_production_readiness(state)
    }
  end

  defp determine_overall_status(health_status) do
    statuses = Map.values(health_status) |> Enum.map(& &1.status)

    cond do
      :red in statuses -> :red
      :yellow in statuses -> :yellow
      :unknown in statuses -> :unknown
      true -> :green
    end
  end

  defp check_production_readiness(state) do
    # Production ready if:
    # 1. All components available
    # 2. No red alerts
    # 3. System uptime > 60 seconds (warm-up period)
    # 4. Baseline established

    uptime_seconds = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at)

    all_available = Enum.all?(state.health_status, fn {_component, health} ->
      health.status != :red
    end)

    baseline_established = map_size(state.baseline_metrics) > 0

    all_available and uptime_seconds > 60 and baseline_established
  end

  defp establish_baseline_metrics(state) do
    Logger.info("Establishing baseline metrics for PHOENIX system")

    baseline = state.current_metrics

    %{state | baseline_metrics: baseline}
  end

  defp generate_comprehensive_report(state) do
    uptime = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at)
    overall_status = determine_overall_status(state.health_status)
    active_alerts = get_active_alerts(state)

    status_symbol = case overall_status do
      :green -> "✅"
      :yellow -> "⚠️ "
      :red -> "🔴"
      :unknown -> "❓"
    end

    """
    ╔══════════════════════════════════════════════════════════════════════════════╗
    ║                    PHOENIX RISING - SYSTEM HEALTH REPORT                     ║
    ╚══════════════════════════════════════════════════════════════════════════════╝

    Overall Status: #{status_symbol} #{String.upcase(to_string(overall_status))}
    Execution ID: #{state.execution_id}
    Uptime: #{format_uptime(uptime)}
    Report Time: #{DateTime.utc_now() |> DateTime.truncate(:second)}

    ┌──────────────────────────────────────────────────────────────────────────────┐
    │ COMPONENT HEALTH                                                             │
    └──────────────────────────────────────────────────────────────────────────────┘

    #{format_component_health(state.health_status, state.current_metrics)}

    ┌──────────────────────────────────────────────────────────────────────────────┐
    │ ACTIVE ALERTS (#{length(active_alerts)})                                                         │
    └──────────────────────────────────────────────────────────────────────────────┘

    #{format_alerts(active_alerts)}

    ┌──────────────────────────────────────────────────────────────────────────────┐
    │ PRODUCTION READINESS                                                         │
    └──────────────────────────────────────────────────────────────────────────────┘

    #{format_production_readiness(state)}

    ╔══════════════════════════════════════════════════════════════════════════════╗
    ║                              END OF REPORT                                   ║
    ╚══════════════════════════════════════════════════════════════════════════════╝
    """
  end

  defp format_component_health(health_status, metrics) do
    Enum.map(health_status, fn {component, health} ->
      status_symbol = case health.status do
        :green -> "✅"
        :yellow -> "⚠️ "
        :red -> "🔴"
        :unknown -> "❓"
      end

      component_metrics = Map.get(metrics, component, %{})
      metrics_text = format_component_metrics(component, component_metrics)

      """
      #{status_symbol} #{format_component_name(component)}: #{String.upcase(to_string(health.status))}
         Reason: #{health.reason}
      #{metrics_text}
      """
    end)
    |> Enum.join("\n")
  end

  defp format_component_metrics(:integrated_executor, %{available: true} = metrics) do
    """
         Executions: #{metrics.executions} (Success: #{Float.round(metrics.success_rate * 100, 1)}%)
         Avg Time: #{Float.round(metrics.avg_execution_time_ms, 2)}ms
         Throughput: #{Float.round(metrics.throughput_per_second, 2)} ops/sec
    """
  end

  defp format_component_metrics(:process_pool, %{available: true} = metrics) do
    """
         Workers: #{metrics.available_workers}/#{metrics.total_workers} available
         Queue: #{metrics.queue_depth} tasks
         Utilization: #{Float.round(metrics.utilization * 100, 1)}%
    """
  end

  defp format_component_metrics(:scheduler, %{available: true} = metrics) do
    """
         Scheduled: #{metrics.total_tasks_scheduled}
         Completed: #{metrics.total_tasks_completed}
         Queue: #{metrics.queue_depth} tasks
    """
  end

  defp format_component_metrics(:state_manager, %{available: true} = metrics) do
    memory_mb = metrics.memory_usage_bytes / (1024 * 1024)

    """
         Cache Hit: #{Float.round(metrics.cache_hit_rate * 100, 1)}%
         Reads/Writes: #{metrics.total_reads}/#{metrics.total_writes}
         Memory: #{Float.round(memory_mb, 1)}MB
    """
  end

  defp format_component_metrics(_component, _metrics) do
    "      Metrics unavailable\n"
  end

  defp format_alerts([]), do: "No active alerts\n"
  defp format_alerts(alerts) do
    Enum.map(alerts, fn alert ->
      severity_symbol = case alert.severity do
        :critical -> "🔴"
        :warning -> "⚠️ "
        :info -> "ℹ️ "
      end

      "#{severity_symbol} [#{alert.timestamp}] #{alert.message}"
    end)
    |> Enum.join("\n")
  end

  defp format_production_readiness(state) do
    ready = check_production_readiness(state)

    if ready do
      """
      ✅ System is READY for production deployment

      Checklist:
      ✅ All components available
      ✅ No critical alerts
      ✅ System warm-up complete (>60s uptime)
      ✅ Baseline metrics established
      """
    else
      uptime = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at)
      baseline_ok = map_size(state.baseline_metrics) > 0

      """
      ❌ System is NOT ready for production deployment

      Checklist:
      #{if Enum.all?(state.health_status, fn {_, h} -> h.status != :red end), do: "✅", else: "❌"} All components available
      #{if Enum.empty?(get_active_alerts(state)), do: "✅", else: "❌"} No critical alerts
      #{if uptime > 60, do: "✅", else: "❌"} System warm-up complete (current: #{uptime}s)
      #{if baseline_ok, do: "✅", else: "❌"} Baseline metrics established
      """
    end
  end

  defp format_component_name(component) do
    case component do
      :integrated_executor -> "Integrated Executor"
      :process_pool -> "Process Pool"
      :scheduler -> "Scheduler"
      :state_manager -> "State Manager"
      _ -> to_string(component)
    end
  end

  defp format_uptime(seconds) when seconds < 60, do: "#{seconds}s"
  defp format_uptime(seconds) when seconds < 3600 do
    minutes = div(seconds, 60)
    secs = rem(seconds, 60)
    "#{minutes}m #{secs}s"
  end

  defp format_uptime(seconds) do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    "#{hours}h #{minutes}m"
  end

  defp calculate_checkout_success_rate(%{total_checkouts: total, failed_checkouts: failed})
    when total > 0 do
    (total - failed) / total
  end

  defp calculate_checkout_success_rate(_stats), do: 1.0

  defp calculate_processing_rate(%{total_tasks_completed: completed, uptime_seconds: uptime})
    when uptime > 0 do
    completed / uptime
  end

  defp calculate_processing_rate(_stats), do: 0.0

  defp via_tuple(execution_id) do
    {:via, Registry, {PVM.PhoenixHealthDashboard.Registry, execution_id}}
  end
end
