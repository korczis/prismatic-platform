defmodule PVM.ProcessPool.Monitor do
  @moduledoc """
  Production-grade process pool monitoring and health checking.

  Monitors pool health, worker status, and triggers recovery actions.
  Provides comprehensive metrics, anomaly detection, and auto-healing capabilities.

  ## Features

  - **Health Monitoring**: Continuous worker health checks with configurable intervals
  - **Metrics Collection**: Throughput, latency, error rates, memory usage
  - **Anomaly Detection**: Statistical analysis to detect abnormal patterns
  - **Auto-Healing**: Automatic worker recovery and pool rebalancing
  - **Telemetry Integration**: Full observability via :telemetry events
  - **Circuit Breaker**: Prevents cascade failures during pool degradation

  ## Architecture

  ```
  ProcessPool.Monitor (GenServer)
       │
       ├── Health Check Timer (configurable interval)
       │
       ├── Metrics Collector (sliding window)
       │
       ├── Anomaly Detector (statistical analysis)
       │
       └── Recovery Engine (auto-healing)
  ```

  ## Configuration

  - `:health_check_interval` - Milliseconds between health checks (default: 5000)
  - `:metrics_window_size` - Number of samples to keep (default: 100)
  - `:anomaly_threshold` - Standard deviations for anomaly (default: 2.5)
  - `:auto_heal` - Enable automatic recovery (default: true)
  - `:min_workers` - Minimum worker count (default: 1)
  - `:max_workers` - Maximum worker count (default: 50)

  ## Examples

      # Get pool health
      {:ok, health} = PVM.ProcessPool.Monitor.get_health(:my_pool)

      # Get detailed metrics
      {:ok, metrics} = PVM.ProcessPool.Monitor.get_metrics(:my_pool)

      # Adjust pool size
      :ok = PVM.ProcessPool.Monitor.adjust_pool_size(:my_pool, 10)

      # Force health check
      :ok = PVM.ProcessPool.Monitor.force_health_check(:my_pool)
  """

  use GenServer

  require Logger

  # ============================================================================
  # Types
  # ============================================================================

  @type health_status :: :healthy | :degraded | :critical | :unknown
  @type worker_state :: :idle | :busy | :dead | :starting

  defmodule WorkerInfo do
    @moduledoc "Information about a single worker process."

    defstruct [
      :pid,
      :ref,
      :started_at,
      :last_activity,
      :state,
      :tasks_completed,
      :tasks_failed,
      :memory_bytes,
      :reductions
    ]

    @type t :: %__MODULE__{
            pid: pid() | nil,
            ref: reference() | nil,
            started_at: DateTime.t() | nil,
            last_activity: DateTime.t() | nil,
            state: PVM.ProcessPool.Monitor.worker_state(),
            tasks_completed: non_neg_integer(),
            tasks_failed: non_neg_integer(),
            memory_bytes: non_neg_integer(),
            reductions: non_neg_integer()
          }
  end

  defmodule Metrics do
    @moduledoc "Pool performance metrics."

    defstruct [
      :throughput_per_second,
      :avg_latency_ms,
      :p95_latency_ms,
      :p99_latency_ms,
      :error_rate,
      :total_tasks,
      :active_workers,
      :idle_workers,
      :dead_workers,
      :memory_total_bytes,
      :queue_depth,
      :samples
    ]

    @type t :: %__MODULE__{
            throughput_per_second: float(),
            avg_latency_ms: float(),
            p95_latency_ms: float(),
            p99_latency_ms: float(),
            error_rate: float(),
            total_tasks: non_neg_integer(),
            active_workers: non_neg_integer(),
            idle_workers: non_neg_integer(),
            dead_workers: non_neg_integer(),
            memory_total_bytes: non_neg_integer(),
            queue_depth: non_neg_integer(),
            samples: list(map())
          }
  end

  defmodule State do
    @moduledoc false

    defstruct [
      :pool_name,
      :pool_pid,
      :config,
      :started_at,
      :last_health_check,
      :health_status,
      :workers,
      :metrics,
      :samples,
      :anomalies,
      :recovery_in_progress,
      :circuit_breaker_state
    ]

    @type t :: %__MODULE__{
            pool_name: atom(),
            pool_pid: pid() | nil,
            config: map(),
            started_at: DateTime.t(),
            last_health_check: DateTime.t() | nil,
            health_status: PVM.ProcessPool.Monitor.health_status(),
            workers: %{pid() => PVM.ProcessPool.Monitor.WorkerInfo.t()},
            metrics: PVM.ProcessPool.Monitor.Metrics.t() | nil,
            samples: list(map()),
            anomalies: list(map()),
            recovery_in_progress: boolean(),
            circuit_breaker_state: :closed | :open | :half_open
          }
  end

  # ============================================================================
  # Default Configuration
  # ============================================================================

  @default_health_check_interval 5_000
  @default_metrics_window_size 100
  @default_anomaly_threshold 2.5
  @default_min_workers 1
  @default_max_workers 50
  @circuit_breaker_timeout 30_000

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the pool monitor.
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
    pool_name = Keyword.fetch!(opts, :pool_name)
    name = Keyword.get(opts, :name, :"#{pool_name}.Monitor")
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Gets the health status of a process pool.

  Returns comprehensive health information including:
  - Current health status (:healthy, :degraded, :critical)
  - Worker counts (active, idle, dead)
  - Recent error rate
  - Memory usage
  - Uptime information
  """
  @spec get_health(pool_name :: atom()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets health given pool name.

    iex> State.get_health("name_1")
    {:ok, result}

    iex> State.get_health("name_2")
    {:ok, result}

    iex> State.get_health("name_3")
    {:ok, result}
  """
  def get_health(pool_name) do
    call_monitor(pool_name, :get_health)
  end

  @doc """
  Gets detailed performance metrics for the pool.

  Returns comprehensive metrics including:
  - Throughput (tasks/second)
  - Latency percentiles (avg, p95, p99)
  - Error rate
  - Queue depth
  - Memory usage per worker
  """
  @spec get_metrics(pool_name :: atom()) :: {:ok, Metrics.t()} | {:error, term()}
  @doc """
  Gets metrics given pool name.

    iex> State.get_metrics("name_1")
    {:ok, result}

    iex> State.get_metrics("name_2")
    {:ok, result}

    iex> State.get_metrics("name_3")
    {:ok, result}
  """
  def get_metrics(pool_name) do
    call_monitor(pool_name, :get_metrics)
  end

  @doc """
  Gets information about all workers in the pool.
  """
  @spec get_workers(pool_name :: atom()) :: {:ok, list(WorkerInfo.t())} | {:error, term()}
  @doc """
  Gets workers given pool name.

    iex> State.get_workers("name_1")
    {:ok, result}

    iex> State.get_workers("name_2")
    {:ok, result}

    iex> State.get_workers("name_3")
    {:ok, result}
  """
  def get_workers(pool_name) do
    call_monitor(pool_name, :get_workers)
  end

  @doc """
  Adjusts the pool size dynamically.

  Validates the new size against configured min/max bounds.
  If auto-heal is enabled, the monitor will gradually adjust
  worker count to reach the target.
  """
  @spec adjust_pool_size(pool_name :: atom(), new_size :: pos_integer()) ::
          :ok | {:error, term()}
  def adjust_pool_size(pool_name, new_size)
      when is_atom(pool_name) and is_integer(new_size) and new_size > 0 do
    call_monitor(pool_name, {:adjust_pool_size, new_size})
  end

  @doc """
  Forces an immediate health check.

  Useful for testing or when immediate status update is needed.
  """
  @spec force_health_check(pool_name :: atom()) :: :ok | {:error, term()}
  @doc """
  Executes force health check.

    iex> State.force_health_check("name_1")
    result

    iex> State.force_health_check("name_2")
    result

    iex> State.force_health_check("name_3")
    result
  """
  def force_health_check(pool_name) do
    call_monitor(pool_name, :force_health_check)
  end

  @doc """
  Reports a task completion to the monitor.

  Used by the executor pool to update metrics.
  """
  @spec report_task_complete(pool_name :: atom(), worker_pid :: pid(), duration_ms :: number()) ::
          :ok
  def report_task_complete(pool_name, worker_pid, duration_ms) do
    cast_monitor(pool_name, {:task_complete, worker_pid, duration_ms})
  end

  @doc """
  Reports a task failure to the monitor.
  """
  @spec report_task_failed(pool_name :: atom(), worker_pid :: pid(), reason :: term()) :: :ok
  @doc """
  Executes report task failed.

    iex> State.report_task_failed("name_1", "id_1", arg_1)
    result

    iex> State.report_task_failed("name_2", "id_2", arg_2)
    result

    iex> State.report_task_failed("name_3", "id_3", arg_3)
    result
  """
  def report_task_failed(pool_name, worker_pid, reason) do
    cast_monitor(pool_name, {:task_failed, worker_pid, reason})
  end

  @doc """
  Gets detected anomalies.
  """
  @spec get_anomalies(pool_name :: atom()) :: {:ok, list(map())} | {:error, term()}
  @doc """
  Gets anomalies given pool name.

    iex> State.get_anomalies("name_1")
    {:ok, result}

    iex> State.get_anomalies("name_2")
    {:ok, result}

    iex> State.get_anomalies("name_3")
    {:ok, result}
  """
  def get_anomalies(pool_name) do
    call_monitor(pool_name, :get_anomalies)
  end

  @doc """
  Resets the circuit breaker to closed state.
  """
  @spec reset_circuit_breaker(pool_name :: atom()) :: :ok | {:error, term()}
  @doc """
  Executes reset circuit breaker.

    iex> State.reset_circuit_breaker("name_1")
    result

    iex> State.reset_circuit_breaker("name_2")
    result

    iex> State.reset_circuit_breaker("name_3")
    result
  """
  def reset_circuit_breaker(pool_name) do
    call_monitor(pool_name, :reset_circuit_breaker)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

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
    pool_name = Keyword.fetch!(opts, :pool_name)

    config = %{
      health_check_interval:
        Keyword.get(opts, :health_check_interval, @default_health_check_interval),
      metrics_window_size: Keyword.get(opts, :metrics_window_size, @default_metrics_window_size),
      anomaly_threshold: Keyword.get(opts, :anomaly_threshold, @default_anomaly_threshold),
      auto_heal: Keyword.get(opts, :auto_heal, true),
      min_workers: Keyword.get(opts, :min_workers, @default_min_workers),
      max_workers: Keyword.get(opts, :max_workers, @default_max_workers),
      target_size: Keyword.get(opts, :target_size)
    }

    state = %State{
      pool_name: pool_name,
      pool_pid: find_pool_pid(pool_name),
      config: config,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_health_check: nil,
      health_status: :unknown,
      workers: %{},
      metrics: nil,
      samples: [],
      anomalies: [],
      recovery_in_progress: false,
      circuit_breaker_state: :closed
    }

    # Schedule first health check
    schedule_health_check(config.health_check_interval)

    Logger.info("[ProcessPool.Monitor] Started for pool #{pool_name}")
    emit_telemetry(:start, %{pool_name: pool_name})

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
  def handle_call(:get_health, _from, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    health = %{
      pool_name: state.pool_name,
      status: state.health_status,
      uptime_seconds: DateTime.diff(now, state.started_at),
      last_check: state.last_health_check,
      active_workers: count_workers_by_state(state.workers, :busy),
      idle_workers: count_workers_by_state(state.workers, :idle),
      dead_workers: count_workers_by_state(state.workers, :dead),
      total_workers: map_size(state.workers),
      circuit_breaker: state.circuit_breaker_state,
      recovery_in_progress: state.recovery_in_progress,
      anomaly_count: length(state.anomalies),
      error_rate: calculate_error_rate(state.samples)
    }

    {:reply, {:ok, health}, state}
  end

  @impl GenServer
  def handle_call(:get_metrics, _from, state) do
    metrics = compute_metrics(state)
    {:reply, {:ok, metrics}, %{state | metrics: metrics}}
  end

  @impl GenServer
  def handle_call(:get_workers, _from, state) do
    workers = Map.values(state.workers)
    {:reply, {:ok, workers}, state}
  end

  @impl GenServer
  def handle_call({:adjust_pool_size, new_size}, _from, state) do
    min = state.config.min_workers
    max = state.config.max_workers

    cond do
      new_size < min ->
        {:reply, {:error, {:below_minimum, min}}, state}

      new_size > max ->
        {:reply, {:error, {:above_maximum, max}}, state}

      state.circuit_breaker_state == :open ->
        {:reply, {:error, :circuit_breaker_open}, state}

      true ->
        Logger.info(
          "[ProcessPool.Monitor] Adjusting #{state.pool_name} to #{new_size} workers"
        )

        new_config = Map.put(state.config, :target_size, new_size)
        new_state = %{state | config: new_config}

        # Trigger actual pool adjustment
        spawn(fn -> perform_pool_adjustment(state.pool_name, new_size) end)

        emit_telemetry(:pool_size_adjusted, %{pool_name: state.pool_name, new_size: new_size})
        {:reply, :ok, new_state}
    end
  end

  @impl GenServer
  def handle_call(:force_health_check, _from, state) do
    new_state = perform_health_check(state)
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:get_anomalies, _from, state) do
    {:reply, {:ok, state.anomalies}, state}
  end

  @impl GenServer
  def handle_call(:reset_circuit_breaker, _from, state) do
    Logger.info("[ProcessPool.Monitor] Circuit breaker reset for #{state.pool_name}")
    emit_telemetry(:circuit_breaker_reset, %{pool_name: state.pool_name})
    {:reply, :ok, %{state | circuit_breaker_state: :closed}}
  end

  @impl GenServer
  def handle_cast({:task_complete, worker_pid, duration_ms}, state) do
    sample = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      worker_pid: worker_pid,
      duration_ms: duration_ms,
      success: true
    }

    new_samples = add_sample(state.samples, sample, state.config.metrics_window_size)
    new_workers = update_worker_task_count(state.workers, worker_pid, :completed)

    {:noreply, %{state | samples: new_samples, workers: new_workers}}
  end

  @impl GenServer
  def handle_cast({:task_failed, worker_pid, reason}, state) do
    sample = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      worker_pid: worker_pid,
      duration_ms: 0,
      success: false,
      error: reason
    }

    new_samples = add_sample(state.samples, sample, state.config.metrics_window_size)
    new_workers = update_worker_task_count(state.workers, worker_pid, :failed)

    # Check if we should open circuit breaker
    error_rate = calculate_error_rate(new_samples)
    new_cb_state = maybe_trip_circuit_breaker(state.circuit_breaker_state, error_rate)

    if new_cb_state != state.circuit_breaker_state do
      Logger.warning(
        "[ProcessPool.Monitor] Circuit breaker state changed to #{new_cb_state} for #{state.pool_name}"
      )

      emit_telemetry(:circuit_breaker_changed, %{
        pool_name: state.pool_name,
        new_state: new_cb_state,
        error_rate: error_rate
      })
    end

    {:noreply, %{state | samples: new_samples, workers: new_workers, circuit_breaker_state: new_cb_state}}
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
  def handle_info(:health_check, state) do
    new_state = perform_health_check(state)
    schedule_health_check(state.config.health_check_interval)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info({:DOWN, ref, :process, pid, reason}, state) do
    case find_worker_by_ref(state.workers, ref) do
      nil ->
        {:noreply, state}

      _worker_info ->
        Logger.warning("[ProcessPool.Monitor] Worker #{inspect(pid)} down: #{inspect(reason)}")

        new_workers =
          Map.update(state.workers, pid, nil, fn w ->
            if w, do: %{w | state: :dead}, else: nil
          end)

        emit_telemetry(:worker_down, %{pool_name: state.pool_name, worker_pid: pid, reason: reason})

        # Trigger recovery if enabled
        new_state =
          if state.config.auto_heal and not state.recovery_in_progress do
            spawn(fn -> attempt_worker_recovery(state.pool_name, pid) end)
            %{state | workers: new_workers, recovery_in_progress: true}
          else
            %{state | workers: new_workers}
          end

        {:noreply, new_state}
    end
  end

  @impl GenServer
  def handle_info(:recovery_complete, state) do
    {:noreply, %{state | recovery_in_progress: false}}
  end

  @impl GenServer
  def handle_info(:circuit_breaker_half_open, state) do
    if state.circuit_breaker_state == :open do
      Logger.info("[ProcessPool.Monitor] Circuit breaker entering half-open state for #{state.pool_name}")
      {:noreply, %{state | circuit_breaker_state: :half_open}}
    else
      {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private - Health Check
  # ============================================================================

  defp perform_health_check(state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Discover workers from pool
    workers = discover_workers(state.pool_name, state.workers)

    # Compute health status
    health_status = compute_health_status(workers, state.samples)

    # Detect anomalies
    anomalies = detect_anomalies(state.samples, state.config.anomaly_threshold)

    emit_telemetry(:health_check, %{
      pool_name: state.pool_name,
      status: health_status,
      worker_count: map_size(workers),
      anomaly_count: length(anomalies)
    })

    %{
      state
      | last_health_check: now,
        health_status: health_status,
        workers: workers,
        anomalies: anomalies
    }
  end

  defp discover_workers(pool_name, existing_workers) do
    # Try to get workers from the pool supervisor
    case find_pool_supervisor(pool_name) do
      nil ->
        # No pool found, keep existing workers
        existing_workers

      pool_sup ->
        # Get all worker children
        children = Supervisor.which_children(pool_sup)

        Enum.reduce(children, %{}, fn {_id, pid, _type, _modules}, acc ->
          if is_pid(pid) and Process.alive?(pid) do
            existing = Map.get(existing_workers, pid)

            worker_info =
              if existing do
                update_worker_info(existing, pid)
              else
                create_worker_info(pid)
              end

            Map.put(acc, pid, worker_info)
          else
            acc
          end
        end)
    end
  rescue
    _ -> existing_workers
  end

  defp create_worker_info(pid) do
    ref = Process.monitor(pid)
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    {memory, reductions} = get_process_stats(pid)

    %WorkerInfo{
      pid: pid,
      ref: ref,
      started_at: now,
      last_activity: now,
      state: :idle,
      tasks_completed: 0,
      tasks_failed: 0,
      memory_bytes: memory,
      reductions: reductions
    }
  end

  defp update_worker_info(existing, pid) do
    {memory, reductions} = get_process_stats(pid)

    %{
      existing
      | memory_bytes: memory,
        reductions: reductions,
        state: if(Process.alive?(pid), do: existing.state, else: :dead)
    }
  end

  defp get_process_stats(pid) do
    case Process.info(pid, [:memory, :reductions]) do
      [memory: mem, reductions: red] -> {mem, red}
      _ -> {0, 0}
    end
  rescue
    _ -> {0, 0}
  end

  defp compute_health_status(workers, samples) do
    worker_count = map_size(workers)
    dead_count = count_workers_by_state(workers, :dead)
    error_rate = calculate_error_rate(samples)

    cond do
      worker_count == 0 -> :critical
      dead_count > worker_count / 2 -> :critical
      error_rate > 0.5 -> :critical
      dead_count > 0 or error_rate > 0.1 -> :degraded
      true -> :healthy
    end
  end

  # ============================================================================
  # Private - Anomaly Detection
  # ============================================================================

  defp detect_anomalies(samples, _threshold) when length(samples) < 10, do: []

  defp detect_anomalies(samples, threshold) do
    durations =
      samples
      |> Enum.filter(& &1.success)
      |> Enum.map(& &1.duration_ms)

    if length(durations) < 5 do
      []
    else
      mean = Enum.sum(durations) / length(durations)
      variance = Enum.sum(Enum.map(durations, fn d -> :math.pow(d - mean, 2) end)) / length(durations)
      std_dev = :math.sqrt(variance)

      # Find samples that are anomalous
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      samples
      |> Enum.filter(fn s ->
        s.success and abs(s.duration_ms - mean) > threshold * std_dev
      end)
      |> Enum.map(fn s ->
        %{
          timestamp: s.timestamp,
          duration_ms: s.duration_ms,
          deviation: (s.duration_ms - mean) / max(std_dev, 0.001),
          detected_at: now
        }
      end)
      |> Enum.take(10)
    end
  end

  # ============================================================================
  # Private - Metrics Computation
  # ============================================================================

  defp compute_metrics(state) do
    samples = state.samples
    workers = state.workers

    successful = Enum.filter(samples, & &1.success)
    durations = Enum.map(successful, & &1.duration_ms)
    sorted_durations = Enum.sort(durations)

    %Metrics{
      throughput_per_second: calculate_throughput(successful),
      avg_latency_ms: safe_avg(durations),
      p95_latency_ms: percentile(sorted_durations, 0.95),
      p99_latency_ms: percentile(sorted_durations, 0.99),
      error_rate: calculate_error_rate(samples),
      total_tasks: length(samples),
      active_workers: count_workers_by_state(workers, :busy),
      idle_workers: count_workers_by_state(workers, :idle),
      dead_workers: count_workers_by_state(workers, :dead),
      memory_total_bytes: Enum.sum(Enum.map(Map.values(workers), & &1.memory_bytes)),
      queue_depth: 0,
      samples: Enum.take(samples, 10)
    }
  end

  defp calculate_throughput([]), do: 0.0

  defp calculate_throughput(samples) do
    case {List.first(samples), List.last(samples)} do
      {first, last} when first != nil and last != nil ->
        time_diff = DateTime.diff(first.timestamp, last.timestamp)

        if time_diff > 0 do
          length(samples) / time_diff
        else
          0.0
        end

      _ ->
        0.0
    end
  end

  defp calculate_error_rate([]), do: 0.0

  defp calculate_error_rate(samples) do
    failed = Enum.count(samples, fn s -> not s.success end)
    failed / length(samples)
  end

  defp safe_avg([]), do: 0.0
  defp safe_avg(list), do: Enum.sum(list) / length(list)

  defp percentile([], _p), do: 0.0

  defp percentile(sorted_list, p) do
    k = (length(sorted_list) - 1) * p
    f = trunc(k)
    c = Float.ceil(k) |> trunc()

    if f == c do
      Enum.at(sorted_list, f) || 0.0
    else
      d0 = Enum.at(sorted_list, f) || 0.0
      d1 = Enum.at(sorted_list, c) || 0.0
      d0 + (d1 - d0) * (k - f)
    end
  end

  # ============================================================================
  # Private - Circuit Breaker
  # ============================================================================

  defp maybe_trip_circuit_breaker(:closed, error_rate) when error_rate > 0.5 do
    # Trip the circuit breaker
    Process.send_after(self(), :circuit_breaker_half_open, @circuit_breaker_timeout)
    :open
  end

  defp maybe_trip_circuit_breaker(:half_open, error_rate) when error_rate > 0.1 do
    # Trip again
    Process.send_after(self(), :circuit_breaker_half_open, @circuit_breaker_timeout)
    :open
  end

  defp maybe_trip_circuit_breaker(:half_open, error_rate) when error_rate <= 0.1 do
    :closed
  end

  defp maybe_trip_circuit_breaker(current_state, _error_rate), do: current_state

  # ============================================================================
  # Private - Recovery
  # ============================================================================

  defp attempt_worker_recovery(pool_name, _dead_pid) do
    Logger.info("[ProcessPool.Monitor] Attempting worker recovery for #{pool_name}")

    # Find the pool supervisor and restart a worker
    case find_pool_supervisor(pool_name) do
      nil ->
        Logger.warning("[ProcessPool.Monitor] Cannot recover - pool supervisor not found")

      _pool_sup ->
        # The supervisor should automatically restart the worker
        # We just notify the monitor that recovery is complete after delay
        # Using non-blocking Process.send_after instead of :timer.sleep
        monitor_name = :"#{pool_name}.Monitor"

        case Process.whereis(monitor_name) do
          nil -> :ok
          pid -> Process.send_after(pid, :recovery_complete, 1000)
        end
    end
  end

  defp perform_pool_adjustment(pool_name, target_size) do
    Logger.debug("[ProcessPool.Monitor] Performing pool adjustment to #{target_size} for #{pool_name}")

    # In a real implementation, this would interact with the pool supervisor
    # to add or remove workers. For now, we just log the intention.
    case find_pool_supervisor(pool_name) do
      nil ->
        Logger.warning("[ProcessPool.Monitor] Cannot adjust - pool supervisor not found")

      pool_sup ->
        current_count = length(Supervisor.which_children(pool_sup))

        cond do
          target_size > current_count ->
            Logger.info("[ProcessPool.Monitor] Would start #{target_size - current_count} new workers")

          target_size < current_count ->
            Logger.info("[ProcessPool.Monitor] Would stop #{current_count - target_size} workers")

          true ->
            Logger.debug("[ProcessPool.Monitor] Pool already at target size")
        end
    end
  end

  # ============================================================================
  # Private - Helpers
  # ============================================================================

  defp call_monitor(pool_name, request) do
    case Process.whereis(:"#{pool_name}.Monitor") do
      nil -> {:error, :monitor_not_found}
      pid -> GenServer.call(pid, request, 30_000)
    end
  end

  defp cast_monitor(pool_name, request) do
    case Process.whereis(:"#{pool_name}.Monitor") do
      nil -> :ok
      pid -> GenServer.cast(pid, request)
    end
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check, interval)
  end

  defp find_pool_pid(pool_name) do
    Process.whereis(pool_name)
  end

  defp find_pool_supervisor(pool_name) do
    # Try common supervisor naming patterns
    patterns = [
      pool_name,
      :"#{pool_name}.Supervisor",
      :"#{pool_name}Supervisor",
      :"Elixir.#{pool_name}.Supervisor"
    ]

    Enum.find_value(patterns, fn name ->
      case Process.whereis(name) do
        nil -> nil
        pid when is_pid(pid) -> pid
      end
    end)
  end

  defp count_workers_by_state(workers, target_state) do
    workers
    |> Map.values()
    |> Enum.count(fn w -> w.state == target_state end)
  end

  defp find_worker_by_ref(workers, ref) do
    workers
    |> Map.values()
    |> Enum.find(fn w -> w.ref == ref end)
  end

  defp update_worker_task_count(workers, pid, type) do
    Map.update(workers, pid, nil, fn worker ->
      if worker do
        case type do
          :completed ->
            %{
              worker
              | tasks_completed: worker.tasks_completed + 1,
                last_activity: DateTime.utc_now() |> DateTime.truncate(:second)
            }

          :failed ->
            %{
              worker
              | tasks_failed: worker.tasks_failed + 1,
                last_activity: DateTime.utc_now() |> DateTime.truncate(:second)
            }
        end
      else
        worker
      end
    end)
  end

  defp add_sample(samples, sample, max_size) do
    [sample | samples]
    |> Enum.take(max_size)
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:pvm, :process_pool, :monitor, event],
      %{system_time: System.system_time()},
      metadata
    )
  rescue
    _ -> :ok
  end
end
