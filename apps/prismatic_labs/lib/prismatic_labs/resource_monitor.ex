defmodule PrismaticLabs.ResourceMonitor do
  @moduledoc """
  Monitors resource usage (CPU, memory, execution time) for sandbox processes.

  Features:
  - Real-time resource tracking
  - Quota enforcement with warnings
  - Telemetry integration
  - Process termination on limit breach
  """

  use GenServer
  require Logger

  alias PrismaticLabs.Telemetry

  # 1 second
  @default_check_interval 1000
  # 80% of limit
  @memory_warning_threshold 0.8
  # 90% of limit
  @cpu_warning_threshold 0.9

  # Client API

  @doc """
  Gets current resource usage for a process.
  """
  @spec get_process_usage(pid()) :: map()
  def get_process_usage(pid) do
    GenServer.call(__MODULE__, {:get_process_usage, pid}, 5_000)
  end

  @doc """
  Sets resource limits for a process.
  """
  @spec set_limits(pid(), map()) :: :ok
  def set_limits(pid, limits) do
    GenServer.cast(__MODULE__, {:set_limits, pid, limits})
  end

  @doc """
  Removes monitoring for a process.
  """
  @spec unmonitor(pid()) :: :ok
  def unmonitor(pid) do
    GenServer.cast(__MODULE__, {:unmonitor, pid})
  end

  @doc """
  Gets usage statistics for all monitored processes.
  """
  @spec get_all_usage() :: map()
  def get_all_usage do
    GenServer.call(__MODULE__, :get_all_usage, 5_000)
  end

  # GenServer implementation

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @impl true
  def init(_) do
    # Schedule first check
    Process.send_after(self(), :check_resources, @default_check_interval)

    state = %{
      monitored_processes: %{},
      usage_history: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:get_process_usage, pid}, _from, state) do
    usage = get_current_usage(pid)
    {:reply, usage, state}
  end

  @impl true
  def handle_call(:get_all_usage, _from, state) do
    all_usage =
      state.monitored_processes
      |> Enum.map(fn {pid, info} ->
        current_usage = get_current_usage(pid)
        {pid, Map.merge(info, current_usage)}
      end)
      |> Enum.into(%{})

    {:reply, all_usage, state}
  end

  @impl true
  def handle_cast({:set_limits, pid, limits}, state) do
    # Monitor process for termination
    Process.monitor(pid)

    process_info = %{
      limits: limits,
      warnings_sent: %{},
      started_at: DateTime.utc_now()
    }

    new_state = %{
      state
      | monitored_processes: Map.put(state.monitored_processes, pid, process_info)
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:unmonitor, pid}, state) do
    new_state = %{
      state
      | monitored_processes: Map.delete(state.monitored_processes, pid),
        usage_history: Map.delete(state.usage_history, pid)
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:check_resources, state) do
    new_state = check_all_processes(state)

    # Schedule next check
    Process.send_after(self(), :check_resources, @default_check_interval)

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    Logger.debug("Process #{inspect(pid)} terminated, removing from monitoring")

    new_state = %{
      state
      | monitored_processes: Map.delete(state.monitored_processes, pid),
        usage_history: Map.delete(state.usage_history, pid)
    }

    {:noreply, new_state}
  end

  # Private functions

  defp check_all_processes(state) do
    Enum.reduce(state.monitored_processes, state, fn {pid, process_info}, acc_state ->
      case Process.alive?(pid) do
        true ->
          check_process_limits(pid, process_info, acc_state)

        false ->
          # Process died, remove from monitoring
          %{
            acc_state
            | monitored_processes: Map.delete(acc_state.monitored_processes, pid),
              usage_history: Map.delete(acc_state.usage_history, pid)
          }
      end
    end)
  end

  defp check_process_limits(pid, process_info, state) do
    current_usage = get_current_usage(pid)
    limits = process_info.limits

    # Update usage history
    history = Map.get(state.usage_history, pid, [])
    # Keep last 60 samples
    updated_history = [current_usage | Enum.take(history, 59)]

    new_state = %{
      state
      | usage_history: Map.put(state.usage_history, pid, updated_history)
    }

    # Check limits and send warnings/terminate if needed
    check_memory_limit(pid, current_usage, limits, process_info)
    check_cpu_limit(pid, current_usage, limits, process_info)
    check_execution_time_limit(pid, current_usage, limits, process_info)

    new_state
  end

  defp check_memory_limit(pid, usage, limits, process_info) do
    # Convert to bytes
    memory_limit = Map.get(limits, :max_memory_mb, 512) * 1024 * 1024
    current_memory = Map.get(usage, :memory_bytes, 0)

    memory_usage_ratio = current_memory / memory_limit

    cond do
      memory_usage_ratio >= 1.0 ->
        Logger.warning("Process #{inspect(pid)} exceeded memory limit, terminating")
        Process.exit(pid, :memory_limit_exceeded)

        Telemetry.emit(:resource_limit_exceeded, %{
          pid: pid,
          limit_type: :memory,
          usage: current_memory,
          limit: memory_limit
        })

      memory_usage_ratio >= @memory_warning_threshold and
          not Map.get(process_info.warnings_sent, :memory, false) ->
        Logger.warning(
          "Process #{inspect(pid)} approaching memory limit: #{round(memory_usage_ratio * 100)}%"
        )

        Telemetry.emit(:resource_warning, %{
          pid: pid,
          limit_type: :memory,
          usage_percentage: memory_usage_ratio
        })

        # Mark warning as sent
        put_in(process_info.warnings_sent[:memory], true)

      true ->
        :ok
    end
  end

  defp check_cpu_limit(pid, usage, limits, process_info) do
    cpu_limit = Map.get(limits, :max_cpu_percent, 50)
    current_cpu = Map.get(usage, :cpu_percent, 0)

    cond do
      current_cpu >= cpu_limit ->
        Logger.warning(
          "Process #{inspect(pid)} exceeded CPU limit: #{current_cpu}% >= #{cpu_limit}%"
        )

        Process.exit(pid, :cpu_limit_exceeded)

        Telemetry.emit(:resource_limit_exceeded, %{
          pid: pid,
          limit_type: :cpu,
          usage: current_cpu,
          limit: cpu_limit
        })

      current_cpu >= cpu_limit * @cpu_warning_threshold and
          not Map.get(process_info.warnings_sent, :cpu, false) ->
        Logger.warning("Process #{inspect(pid)} approaching CPU limit: #{current_cpu}%")

        Telemetry.emit(:resource_warning, %{
          pid: pid,
          limit_type: :cpu,
          usage_percentage: current_cpu / cpu_limit
        })

        put_in(process_info.warnings_sent[:cpu], true)

      true ->
        :ok
    end
  end

  defp check_execution_time_limit(pid, _usage, limits, process_info) do
    time_limit_ms = Map.get(limits, :max_execution_time_ms, 30_000)
    elapsed_ms = DateTime.diff(DateTime.utc_now(), process_info.started_at, :millisecond)

    if elapsed_ms >= time_limit_ms do
      Logger.warning("Process #{inspect(pid)} exceeded execution time limit, terminating")
      Process.exit(pid, :execution_time_exceeded)

      Telemetry.emit(:resource_limit_exceeded, %{
        pid: pid,
        limit_type: :execution_time,
        usage: elapsed_ms,
        limit: time_limit_ms
      })
    end
  end

  defp get_current_usage(pid) do
    case Process.info(pid, [:memory, :total_heap_size, :message_queue_len, :reductions]) do
      nil ->
        %{
          memory_bytes: 0,
          heap_size: 0,
          message_queue_len: 0,
          reductions: 0,
          cpu_percent: 0,
          alive: false
        }

      info ->
        %{
          memory_bytes: Keyword.get(info, :memory, 0),
          heap_size: Keyword.get(info, :total_heap_size, 0),
          message_queue_len: Keyword.get(info, :message_queue_len, 0),
          reductions: Keyword.get(info, :reductions, 0),
          cpu_percent: estimate_cpu_usage(pid),
          alive: true
        }
    end
  end

  # CPU usage estimation based on reduction rate over monitoring interval.
  # Reductions are a proxy for CPU work in the BEAM VM.
  # We track previous reductions per process and compute delta per interval.
  # A single scheduler core executes ~2M reductions/sec under full load,
  # so we normalize against that baseline.
  @reductions_per_core_per_sec 2_000_000
  @cpu_estimation_table :prismatic_labs_cpu_tracking

  defp estimate_cpu_usage(pid) do
    ensure_cpu_table()

    case Process.info(pid, [:reductions]) do
      nil ->
        0.0

      [{:reductions, current_reductions}] ->
        now_mono = System.monotonic_time(:millisecond)

        case :ets.lookup(@cpu_estimation_table, pid) do
          [{^pid, prev_reductions, prev_time}] ->
            elapsed_ms = max(now_mono - prev_time, 1)
            delta = max(current_reductions - prev_reductions, 0)
            # Reductions per second
            rate = delta / (elapsed_ms / 1000.0)
            # Normalize against single core capacity
            schedulers = System.schedulers_online()
            total_capacity = @reductions_per_core_per_sec * schedulers
            cpu_pct = min(rate / total_capacity * 100.0, 100.0)

            :ets.insert(@cpu_estimation_table, {pid, current_reductions, now_mono})
            Float.round(cpu_pct, 2)

          [] ->
            # First measurement -- store baseline, return 0
            :ets.insert(@cpu_estimation_table, {pid, current_reductions, now_mono})
            0.0
        end
    end
  end

  defp ensure_cpu_table do
    case :ets.whereis(@cpu_estimation_table) do
      :undefined ->
        :ets.new(@cpu_estimation_table, [:set, :public, :named_table, read_concurrency: true])

      _ref ->
        :ok
    end
  end
end
